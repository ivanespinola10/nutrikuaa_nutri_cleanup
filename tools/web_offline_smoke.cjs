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
async function enterPassword(page, name, value) {
  // Focus first so Flutter attaches its active input before keyboard events.
  const input = page.getByRole('textbox', {name, exact: true});
  await input.click({timeout});
  await input.press('ControlOrMeta+a');
  await input.pressSequentially(value);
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
  const field = page.getByRole('textbox', {name, exact: true});
  await field.click({timeout: 45000});
  await field.press('ControlOrMeta+a');
  await field.pressSequentially(value);
}
async function verifyPersistedCiphertext(page) {
  // This is read-only inspection of the actual IndexedDB VFS, not a second
  // clinical SQLite connection. No key or patient data is logged.
  const result = await page.evaluate(async marker => {
    const names = await indexedDB.databases();
    if (!names.some(item => item.name === 'sqflite_databases')) {
      throw Error('SQLite IndexedDB database missing');
    }
    const db = await new Promise((resolve, reject) => {
      const request = indexedDB.open('sqflite_databases');
      request.onsuccess = () => resolve(request.result);
      request.onerror = () => reject(Error('Could not read SQLite VFS'));
    });
    try {
      const file = await new Promise((resolve, reject) => {
        const tx = db.transaction(['files', 'blocks'], 'readonly');
        const cursor = tx.objectStore('files').openCursor();
        cursor.onerror = () => reject(Error('Could not list SQLite VFS files'));
        cursor.onsuccess = () => {
          const entry = cursor.result;
          if (!entry) { reject(Error('Actual clinical database file missing')); return; }
          const name = entry.value.name;
          if (name !== 'nutrikuaa_clinical_v1.db' && !name.endsWith('/nutrikuaa_clinical_v1.db')) {
            entry.continue();
            return;
          }
          const key = entry.primaryKey;
          const read = tx.objectStore('blocks').getAll(IDBKeyRange.bound([key, 0], [key, Number.MAX_SAFE_INTEGER]));
          read.onerror = () => reject(Error('Could not read encrypted blocks'));
          read.onsuccess = () => resolve({length: entry.value.length, blocks: read.result});
        };
      });
      const blocks = [];
      for (const value of file.blocks) {
        const buffer = value instanceof Blob ? await value.arrayBuffer() : value;
        blocks.push(new Uint8Array(buffer));
      }
      const data = new Uint8Array(blocks.reduce((n, block) => n + block.byteLength, 0));
      let offset = 0;
      for (const block of blocks) { data.set(block, offset); offset += block.byteLength; }
      const decoded = new TextDecoder('latin1').decode(data.subarray(0, file.length));
      return {bytes: file.length, storedBytes: data.byteLength, plaintextHeader: decoded.startsWith('SQLite format 3'), plaintextPatient: decoded.includes(marker)};
    } finally {
      db.close();
    }
  }, syntheticFirstName);
  assert(result.bytes > 100 && result.storedBytes >= result.bytes, 'Clinical file is missing or incomplete');
  assert.equal(result.plaintextHeader, false, 'Actual clinical SQLite has a plaintext header');
  assert.equal(result.plaintextPatient, false, 'Actual clinical SQLite contains the plaintext patient marker');
  console.log('Actual persisted clinical SQLite is ciphertext (header and synthetic marker absent)');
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
    await offlinePage.getByText('No se pudo desbloquear.', {exact: false}).waitFor({timeout});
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
    await enterPassword(reopenedPage, 'Contraseña local', password);
    await reopenedPage.getByRole('button', {name: 'Desbloquear', exact: true}).click();
    await openPatients(reopenedPage);
    assert(reopenPhases.includes('NUTRI_QA sqlite configure-complete'), 'Patient reopen did not authenticate SQLite');
    await reopenedPage.getByText(syntheticPatient, {exact: false}).first().waitFor({timeout: 45000});
    console.log('Synthetic patient recovered via the UI after closing and reopening offline');
    await verifyPersistedCiphertext(reopenedPage);
    assert.equal(external.length, 0, 'Unexpected external request during full offline workflow: ' + external.join(', '));
  } catch (error) {
    if (activePage && !activePage.isClosed()) {
      // Test context contains synthetic fixtures only. Never log input values.
      const ui = await activePage.locator('body').ariaSnapshot().catch(() => 'unavailable');
      console.log('Vault UI state:', ui.replaceAll(password, '[redacted]').replaceAll('incorrect-password', '[redacted]'));
      await activePage.screenshot({path: '/tmp/nutri-browser/vault-smoke-failure.png'}).catch(() => {});
    }
    throw error;
  } finally {
    await browser.close();
  }
})().catch(error => { console.error(error); process.exitCode = 1; });
