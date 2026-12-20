'use strict';
const assert = require('node:assert/strict');
const { chromium } = require('playwright');
const origin = 'http://127.0.0.1:8080';
const password = 'synthetic-only-12-characters';
const timeout = 120000;
const syntheticFirstName = 'NUTRIQA_PATIENT_F82D12';
const syntheticLastName = 'SOLO PRUEBA';
const syntheticPatient = syntheticFirstName + ' ' + syntheticLastName;
function observe(page) {
  const phases = [];
  page.on('pageerror', e => console.error('Page error:', e.message));
  page.on('console', m => {
    if (m.text().startsWith('NUTRI_QA ')) phases.push(m.text());
    if (m.type() === 'error' || m.text().startsWith('NUTRI_QA ')) console.log(m.text());
  });
  page.on('requestfailed', r => console.error('Request failed:', r.url(), r.failure()?.errorText));
  return phases;
}
async function fillVerified(page, name, value) {
  // Flutter may replace the accessibility input on focus. Playwright fill()
  // can update its DOM value without updating the Dart TextEditingController.
  // Exercise the actual user keyboard path, allow the engine to settle, and
  // verify the complete synthetic value before submitting.
  const input = page.getByRole('textbox', {name, exact: true});
  for (let attempt = 0; attempt < 3; attempt++) {
    await input.click({timeout: 45000});
    await page.waitForTimeout(350);
    await input.press('ControlOrMeta+a');
    await input.press('Backspace');
    await input.pressSequentially(value, {delay: 65});
    await page.waitForTimeout(350);
    if (await input.inputValue() === value) return;
  }
  throw Error('Could not enter complete synthetic value in: ' + name);
}
async function enterPassword(page, name, value) {
  await fillVerified(page, name, value);
}
async function expectAccessGate(page) {
  const start = page.getByRole('button', {name: 'Empezar gratis'});
  await start.waitFor({timeout: 45000});
}
async function openPatients(page) {
  // Flutter's rail may expose a tab or button depending on the engine.
  const nav = page.getByRole('tab', {name: /Pacientes/})
    .or(page.getByRole('button', {name: /^Pacientes\b/}))
    .or(page.getByText('Pacientes', {exact: true})).first();
  await nav.click({timeout: 45000});
  await page.getByRole('button', {name: 'Nuevo paciente', exact: true}).waitFor({timeout: 45000});
}
async function enterText(page, name, value) {
  await fillVerified(page, name, value);
}
async function verifyPersistedCiphertext(page) {
  // Inspect the real OPFS file read-only while the vault is still locked.
  // Do not ask SQLite for an in-memory copy and do not expose any bytes.
  const result = await page.evaluate(async marker => {
    const root = await navigator.storage.getDirectory();
    const sqflite = await root.getDirectoryHandle('sqflite');
    const vault = await sqflite.getDirectoryHandle('nutrikuaa_clinical_v1.db');
    const handle = await vault.getFileHandle('database');
    const file = await handle.getFile();
    const decoded = new TextDecoder('latin1').decode(await file.arrayBuffer());
    return {bytes: file.size, plaintextHeader: decoded.startsWith('SQLite format 3'),
      plaintextPatient: decoded.includes(marker)};
  }, syntheticFirstName);
  assert(result.bytes > 100, 'Clinical OPFS file is missing or incomplete');
  assert.equal(result.plaintextHeader, false, 'Actual clinical SQLite has a plaintext header');
  assert.equal(result.plaintextPatient, false, 'Actual clinical SQLite contains the plaintext patient marker');
  console.log('Actual persisted clinical OPFS SQLite is ciphertext (header and synthetic marker absent)');
}
(async () => {
  const browser = await chromium.launch({ headless: true });
  let activePage;
  try {
    const context = await browser.newContext({ viewport: {width: 1440, height: 900} });
    const page = await context.newPage();
    activePage = page;
    observe(page);
    const external = [];
    context.on('request', req => {
      if (/^https?:/.test(req.url()) && !req.url().startsWith(origin + '/')) external.push(req.url());
    });
    await page.goto(origin + '/', { waitUntil: 'load', timeout });
    await page.waitForFunction(() => window.nutriPwaStatus?.offlineReady === true, null, {timeout: 180000});
    await enterPassword(page, 'Contraseña local', password);
    await enterPassword(page, 'Confirmar contraseña local', password);
    await page.getByRole('button', {name: 'Crear y continuar'}).click();
    await expectAccessGate(page);
    console.log('New encrypted vault opened; local access gate rendered');
    // The first tab holds both the clinical connection and Web Lock. A
    // competing tab must fail closed before creating a private SQLite worker.
    const competingPage = await context.newPage();
    activePage = competingPage;
    observe(competingPage);
    await competingPage.goto(origin + '/', {waitUntil: 'load', timeout});
    await competingPage.getByText('No se pudo verificar el almacenamiento local.', {exact: false}).waitFor({timeout: 45000});
    assert.equal(await competingPage.getByRole('textbox', {name: 'Contraseña local', exact: true}).count(), 0, 'Competing tab offered an unlock');
    assert.equal(await competingPage.getByRole('button', {name: 'Empezar gratis'}).count(), 0, 'Competing tab accessed the app');
    console.log('Competing tab blocked before clinical storage initialization');
    await competingPage.close();
    await page.close();
    await context.setOffline(true);
    const offlinePage = await context.newPage();
    activePage = offlinePage;
    const offlinePhases = observe(offlinePage);
    await offlinePage.goto(origin + '/', { waitUntil: 'load', timeout });
    await enterPassword(offlinePage, 'Contraseña local', 'incorrect-password');
    await offlinePage.getByRole('button', {name: 'Desbloquear', exact: true}).click();
    await offlinePage.getByText('No se pudo desbloquear.', {exact: false})
      .or(offlinePage.getByText('Utiliza entre 12 y 256 caracteres', {exact: false}))
      .waitFor({timeout: 45000});
    assert.equal(await offlinePage.getByText('Utiliza entre 12 y 256 caracteres', {exact: false}).count(), 0,
      'Synthetic wrong password did not reach the Dart controller intact');
    assert(offlinePhases.includes('NUTRI_QA sqlite configure-failed'), 'Expected rejection by the clinical database authentication callback');
    await enterPassword(offlinePage, 'Contraseña local', password);
    await offlinePage.getByRole('button', {name: 'Desbloquear', exact: true}).click();
    await expectAccessGate(offlinePage);
    assert(offlinePhases.includes('NUTRI_QA sqlite configure-complete'), 'Correct key did not reach authenticated SQLite configuration');
    const results = await offlinePage.evaluate(async () => {
      const paths = ['sqlite3.wasm', 'sqlite3mc.wasm', 'sqflite_sw.js', 'assets/assets/data/nutrikuaa_foods.db', 'assets/assets/data/food_db_manifest.json'];
      return Promise.all(paths.map(async path => {
        const response = await fetch(path);
        return { path, ok: response.ok, bytes: (await response.arrayBuffer()).byteLength };
      }));
    });
    for (const item of results) assert(item.ok && item.bytes > 0, 'Missing offline asset: ' + item.path);
    assert.equal(external.length, 0, 'Unexpected external startup request: ' + external.join(', '));
    console.log('Offline vault unlock and bundled SQLite resources: OK');

    // Continue offline: consent, create a real record via the product UI, then
    // close the document (including its dedicated worker) and reopen it.
    await offlinePage.getByRole('button', {name: 'Empezar gratis'}).click();
    await offlinePage.getByRole('button', {name: 'Aceptar y continuar'}).click({timeout: 45000});
    await openPatients(offlinePage);
    await offlinePage.getByRole('button', {name: 'Nuevo paciente', exact: true}).click();
    await enterText(offlinePage, 'Nombre', syntheticFirstName);
    await enterText(offlinePage, 'Apellido', syntheticLastName);
    await offlinePage.getByRole('button', {name: 'Crear paciente', exact: true}).click({timeout: 45000});
    await offlinePage.getByRole('button', {name: 'Guardar ficha y objetivos'}).waitFor({timeout: 45000});
    await offlinePage.getByText(syntheticPatient, {exact: false}).first().waitFor({timeout: 45000});
    console.log('Synthetic patient created via the actual application while offline');
    await offlinePage.close();
    const reopenedPage = await context.newPage();
    activePage = reopenedPage;
    const reopenPhases = observe(reopenedPage);
    await reopenedPage.goto(origin + '/', {waitUntil: 'load', timeout});
    await reopenedPage.getByRole('button', {name: 'Desbloquear', exact: true}).waitFor({timeout: 45000});
    await verifyPersistedCiphertext(reopenedPage);
    await enterPassword(reopenedPage, 'Contraseña local', password);
    await reopenedPage.getByRole('button', {name: 'Desbloquear', exact: true}).click();
    await openPatients(reopenedPage);
    assert(reopenPhases.includes('NUTRI_QA sqlite configure-complete'), 'Patient reopen did not authenticate SQLite');
    await reopenedPage.getByText(syntheticPatient, {exact: false}).first().waitFor({timeout: 45000});
    console.log('Synthetic patient recovered via the UI after closing and reopening offline');
    assert.equal(external.length, 0, 'Unexpected external request during full offline workflow: ' + external.join(', '));
  } catch (error) {
    if (activePage && !activePage.isClosed()) {
      // Test context contains synthetic fixtures only. Never log input values.
      const ui = await activePage.locator('body').ariaSnapshot().catch(() => 'unavailable');
      console.log('Vault UI state:', ui.replace(/^([ \t]*- textbox(?: "[^"]*")?):.*$/gm, '$1: [redacted]').replaceAll(password, '[redacted]').replaceAll('incorrect-password', '[redacted]'));
      await activePage.screenshot({path: '/tmp/nutri-browser/vault-smoke-failure.png'}).catch(() => {});
    }
    throw error;
  } finally {
    await browser.close();
  }
})().catch(error => { console.error(error); process.exitCode = 1; });
