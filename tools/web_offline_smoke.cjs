'use strict';
const {waitForStatus} = require('./web_policy.cjs');
const assert = require('node:assert/strict');
const fs = require('node:fs/promises');
const crypto = require('node:crypto');
const { chromium } = require('playwright');
const origin = 'http://127.0.0.1:8080';
const password = 'synthetic-only-12-characters';
const timeout = 120000;
const backupPassword = 'synthetic-backup-only-4821';
const wrongBackupPassword = 'synthetic-backup-incorrect';
const recoveryVaultPassword = 'synthetic-recovery-vault-5487';
const sentinelFirstName = 'NUTRIQA_KEEP_EXISTING_39F2';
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
async function openSettings(page) {
  const nav = page.getByRole('tab', {name: /Configuración/})
    .or(page.getByRole('button', {name: /^Configuración\b/}))
    .or(page.getByText('Configuración', {exact: true})).first();
  await nav.click({timeout: 45000});
  // The settings card can extend below a normal desktop viewport. Scroll the
  // real Flutter view so both export and import controls are reachable.
  await page.setViewportSize({width: 1440, height: 1200});
  await page.mouse.move(1000, 850);
  await page.mouse.wheel(0, 1200);
  await page.getByRole('button', {name: 'Guardar copia', exact: true})
    .waitFor({timeout: 45000});
}
async function startNewPatient(page) {
  const create = page.getByRole('button', {name: 'Crear paciente', exact: true});
  // An in-flight refresh can leave the existing record selected. Never
  // type into an edit form. Retry only the non-destructive New action.
  for (let i = 0; i < 3; i++) {
    await page.getByRole('button', {name: 'Nuevo paciente', exact: true}).click();
    if (await create.waitFor({timeout: 3500}).then(() => true, () => false)) return;
  }
  throw Error('New patient form did not open');
}
async function createPatient(page, firstName, lastName) {
  await startNewPatient(page);
  await enterText(page, 'Nombre', firstName);
  await enterText(page, 'Apellido', lastName);
  await page.getByRole('button', {name: 'Crear paciente', exact: true}).click({timeout: 45000});
  await page.getByRole('button', {name: 'Guardar ficha y objetivos'}).waitFor({timeout: 45000});
  await page.getByText(firstName + ' ' + lastName, {exact: false}).first().waitFor({timeout: 45000});
}
async function downloadEncryptedBackup(page) {
  await openSettings(page);
  await page.getByRole('button', {name: 'Guardar copia', exact: true}).click();
  await enterPassword(page, 'Contraseña de la copia', backupPassword);
  await enterPassword(page, 'Confirmar contraseña', backupPassword);
  const [download] = await Promise.all([
    page.waitForEvent('download', {timeout: 90000}),
    page.getByRole('button', {name: 'Guardar', exact: true}).click(),
  ]);
  const name = download.suggestedFilename();
  assert(name.endsWith('_secure.nutrikuaa'), 'Encrypted backup filename is not correct');
  assert.equal(await download.failure(), null, 'Backup download failed');
  const bytes = await fs.readFile(await download.path());
  // Verify the actual exported bytes independently with Node crypto. Never
  // print the key, decrypted JSON, ciphertext, or professional records.
  const envelope = JSON.parse(bytes.toString('utf8'));
  assert.equal(envelope.format, 'nutrikuaa-nutri-encrypted-backup');
  assert.equal(envelope.version, 1);
  assert.equal(envelope.kdf, 'PBKDF2-HMAC-SHA256');
  assert.equal(envelope.iterations, 250000);
  assert.equal(envelope.cipher, 'AES-256-GCM');
  assert(!Object.hasOwn(envelope, 'tables'), 'Plaintext tables unexpectedly present');
  assert(!bytes.includes(Buffer.from(syntheticFirstName)), 'Patient marker leaked into backup');
  const salt = Buffer.from(envelope.salt, 'base64');
  const nonce = Buffer.from(envelope.nonce, 'base64');
  const mac = Buffer.from(envelope.mac, 'base64');
  const cipher = Buffer.from(envelope.ciphertext, 'base64');
  assert(salt.length === 16 && nonce.length === 12 && mac.length === 16 && cipher.length > 0,
    'Backup crypto envelope is incomplete');
  const key = crypto.pbkdf2Sync(backupPassword, salt, envelope.iterations, 32, 'sha256');
  const decipher = crypto.createDecipheriv('aes-256-gcm', key, nonce);
  decipher.setAuthTag(mac);
  const clear = Buffer.concat([decipher.update(cipher), decipher.final()]);
  const payload = JSON.parse(clear.toString('utf8'));
  assert(payload.format === 'nutrikuaa-nutri-backup', 'Unexpected decrypted format');
  assert(Array.isArray(payload.tables?.patients) &&
    payload.tables.patients.length === 1 &&
    payload.tables.patients[0].first_name === syntheticFirstName &&
    payload.tables.patients[0].last_name === syntheticLastName,
    'Actual downloaded backup did not contain the expected single synthetic patient');
  key.fill(0);
  clear.fill(0);
  console.log('Offline encrypted backup downloaded and independently authenticated');
  return {name, bytes};
}
async function chooseEncryptedBackup(page, backup, value) {
  const [chooser] = await Promise.all([
    page.waitForEvent('filechooser', {timeout: 45000}),
    page.getByRole('button', {name: 'Restaurar copia', exact: true}).click(),
  ]);
  await chooser.setFiles({name: backup.name, mimeType: 'application/octet-stream', buffer: backup.bytes});
  await enterPassword(page, 'Contraseña de la copia', value);
  await page.getByRole('button', {name: 'Desbloquear', exact: true}).click();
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
    const checkPolicy = await require('./web_policy.cjs')(context);
    const external = [];
    context.on('request', req => {
      if (/^https?:/.test(req.url()) && !req.url().startsWith(origin + '/')) external.push(new URL(req.url()).origin);
    });
    await page.goto(origin + '/', { waitUntil: 'load', timeout });
    await waitForStatus(page, 'offlineReady', true, 180000);
    const storageStatus = async () => {
      const state = await page.evaluate(() => window.nutriPwaStatus.persisted);
      const message = state === true ? 'Almacenamiento persistente confirmado.'
        : state === false ? 'El navegador podría liberar espacio y borrar tus datos.'
        : 'No pudimos verificar si el navegador conservará tus datos.';
      await page.getByText(message, {exact: false}).first().waitFor({timeout: 15000});
      return state;
    };
    // Wait for inspection to replace the loading layout before clicking the tile.
    await page.getByRole('button', {name: 'Comenzar gratis', exact:true}).waitFor({timeout:45000});
    await storageStatus();
    const help = page.getByRole('button', {name: '¿Cómo protejo mis datos?', exact:true});
    const warning = page.getByText('Si borrás los datos del sitio', {exact:false}).first();
    await help.click({timeout:45000});
    await warning.waitFor({timeout:15000});
    await help.click();
    await warning.waitFor({state:'hidden',timeout:15000});
    await waitForStatus(page, 'persistenceChecks', 1, 15000);
    if ((await storageStatus()) !== true) {
      await page.getByRole('button', {name: 'Pedir al navegador que conserve mis datos'}).click();
      await waitForStatus(page, 'persistenceChecks', 2, 15000);
      await storageStatus();
    }
    console.log('Browser storage status and data-clearing warning verified');
    await enterPassword(page, 'Creá una contraseña', password);
    await enterPassword(page, 'Confirmá tu contraseña', password);
    await page.getByRole('button', {name: 'Comenzar gratis'}).click();
    await expectAccessGate(page);
    console.log('New encrypted vault opened; local access gate rendered');
    // The first tab holds both the clinical connection and Web Lock. A
    // competing tab must fail closed before creating a private SQLite worker.
    const competingPage = await context.newPage();
    activePage = competingPage;
    observe(competingPage);
    await competingPage.goto(origin + '/', {waitUntil: 'load', timeout});
    await competingPage.getByText('Nutri ya está abierto en otra pestaña', {exact: false}).waitFor({timeout: 45000});
    assert.equal(await competingPage.getByRole('textbox', {name: 'Contraseña local', exact: true}).count(), 0, 'Competing tab offered an unlock');
    assert.equal(await competingPage.getByRole('button', {name: 'Empezar gratis'}).count(), 0, 'Competing tab accessed the app');
    console.log('Competing tab blocked before clinical storage initialization');
    await page.close();
    await competingPage.getByRole('button', {name: 'Reintentar', exact: true}).click();
    await competingPage.getByRole('button', {name: 'Ingresar a mi espacio', exact: true})
      .waitFor({timeout: 45000});
    console.log('Retry after lock release returns to password prompt');
    await competingPage.close();
    await context.setOffline(true);
    const offlinePage = await context.newPage();
    activePage = offlinePage;
    const offlinePhases = observe(offlinePage);
    await offlinePage.goto(origin + '/', { waitUntil: 'load', timeout });
    await enterPassword(offlinePage, 'Contraseña local', 'incorrect-password');
    await offlinePage.getByRole('button', {name: 'Ingresar a mi espacio', exact: true}).click();
    await offlinePage.getByText('No se pudo desbloquear.', {exact: false})
      .or(offlinePage.getByText('Utiliza entre 12 y 256 caracteres', {exact: false}))
      .waitFor({timeout: 45000});
    assert.equal(await offlinePage.getByText('Utiliza entre 12 y 256 caracteres', {exact: false}).count(), 0,
      'Synthetic wrong password did not reach the Dart controller intact');
    assert(offlinePhases.includes('NUTRI_QA sqlite configure-failed'), 'Expected rejection by the clinical database authentication callback');
    await enterPassword(offlinePage, 'Contraseña local', password);
    await offlinePage.getByRole('button', {name: 'Ingresar a mi espacio', exact: true}).click();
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
    await offlinePage.getByRole('button', {name: 'Omitir guía', exact: true}).click({timeout: 45000});
    await openPatients(offlinePage);
    await createPatient(offlinePage, syntheticFirstName, syntheticLastName);
    console.log('Synthetic patient created via the actual application while offline');
    await offlinePage.close();
    const reopenedPage = await context.newPage();
    activePage = reopenedPage;
    const reopenPhases = observe(reopenedPage);
    await reopenedPage.goto(origin + '/', {waitUntil: 'load', timeout});
    await reopenedPage.getByRole('button', {name: 'Ingresar a mi espacio', exact: true}).waitFor({timeout: 45000});
    await verifyPersistedCiphertext(reopenedPage);
    await enterPassword(reopenedPage, 'Contraseña local', password);
    await reopenedPage.getByRole('button', {name: 'Ingresar a mi espacio', exact: true}).click();
    await openPatients(reopenedPage);
    assert(reopenPhases.includes('NUTRI_QA sqlite configure-complete'), 'Patient reopen did not authenticate SQLite');
    await reopenedPage.getByText(syntheticPatient, {exact: false}).first().waitFor({timeout: 45000});
    console.log('Synthetic patient recovered via the UI after closing and reopening offline');
    const backup = await downloadEncryptedBackup(reopenedPage);
    checkPolicy(4);
    await context.close();

    // New browser context = independent storage, consent and vault password.
    // The public resources are installed once, then ALL recovery occurs offline.
    const recoveryContext = await browser.newContext({
      viewport: {width: 1440, height: 1200},
    });
    recoveryContext.on('request', req => {
      if (/^https?:/.test(req.url()) && !req.url().startsWith(origin + '/')) external.push(new URL(req.url()).origin);
    });
    const checkRecovery = await require('./web_policy.cjs')(recoveryContext);
    const recoveryPage = await recoveryContext.newPage();
    activePage = recoveryPage;
    observe(recoveryPage);
    await recoveryPage.goto(origin + '/', {waitUntil: 'load', timeout});
    await waitForStatus(recoveryPage, 'offlineReady', true, 180000);
    await recoveryContext.setOffline(true);
    await enterPassword(recoveryPage, 'Creá una contraseña', recoveryVaultPassword);
    await enterPassword(recoveryPage, 'Confirmá tu contraseña', recoveryVaultPassword);
    await recoveryPage.getByRole('button', {name: 'Comenzar gratis'}).click();
    await expectAccessGate(recoveryPage);
    await recoveryPage.getByRole('button', {name: 'Empezar gratis'}).click();
    await recoveryPage.getByRole('button', {name: 'Aceptar y continuar'}).click({timeout: 45000});
    await recoveryPage.getByRole('button', {name: 'Omitir guía', exact: true}).click({timeout: 45000});
    await openPatients(recoveryPage);
    await recoveryPage.getByText('Todavía no hay pacientes.', {exact: true}).waitFor({timeout: 45000});
    // A synthetic sentinel makes a destructive wrong-password regression fail
    // even if the imported patient is not yet present.
    await recoveryPage.getByRole('button', {name: 'Importar', exact: true}).click();
    const [csvPicker] = await Promise.all([
      recoveryPage.waitForEvent('filechooser', {timeout: 45000}),
      recoveryPage.getByRole('button', {name: 'Elegir archivo', exact: true}).click(),
    ]);
    const row = sentinelFirstName + ';' + syntheticLastName;
    await csvPicker.setFiles({name: 'synthetic.csv', mimeType: 'text/csv',
      buffer: Buffer.from('Nombre;Apellido\n' + row + '\n' + row)});
    await recoveryPage.getByRole('button', {name: 'Importar (1)', exact: true}).click({timeout: 45000});
    await recoveryPage.getByText(sentinelFirstName + ' ' + syntheticLastName, {exact: false})
      .first().waitFor({timeout: 45000});
    console.log('Offline CSV import skipped the duplicate and saved the selected patient');
    await openSettings(recoveryPage);
    await chooseEncryptedBackup(recoveryPage, backup, wrongBackupPassword);
    await recoveryPage.getByText('No se pudo desbloquear el respaldo.', {exact: false})
      .first().waitFor({timeout: 60000});
    assert.equal(await recoveryPage.getByRole('button', {name: 'Restaurar', exact: true}).count(), 0,
      'Wrong backup password must never offer the destructive restore confirmation');
    await openPatients(recoveryPage);
    await recoveryPage.getByText(sentinelFirstName + ' ' + syntheticLastName, {exact: false})
      .first().waitFor({timeout: 45000});
    assert.equal(await recoveryPage.getByText(syntheticPatient, {exact: false}).count(), 0);
    console.log('Wrong backup password rejected without replacing existing synthetic records');
    await openSettings(recoveryPage);
    await chooseEncryptedBackup(recoveryPage, backup, backupPassword);
    await recoveryPage.getByText('La restauración reemplazará los datos locales actuales', {exact: false})
      .waitFor({timeout: 60000});
    await recoveryPage.getByRole('button', {name: 'Restaurar', exact: true}).click();
    // Flutter may expose the same snackbar content in the semantic tree
    // and in its aria-live announcement. Subsequent assertions verify the
    // restored patient, absence of the sentinel, and encrypted restart.
    await recoveryPage.getByText('Copia restaurada: 1 paciente(s), 0 plan(es).', {exact: true})
      .first().waitFor({timeout: 60000});
    await openPatients(recoveryPage);
    await recoveryPage.getByText(syntheticPatient, {exact: false}).first().waitFor({timeout: 45000});
    assert.equal(await recoveryPage.getByText(sentinelFirstName + ' ' + syntheticLastName, {exact: false}).count(), 0,
      'Confirmed restore did not replace the existing synthetic data');
    await recoveryPage.close();
    const restoredPage = await recoveryContext.newPage();
    activePage = restoredPage;
    const restorePhases = observe(restoredPage);
    await restoredPage.goto(origin + '/', {waitUntil: 'load', timeout});
    await restoredPage.getByRole('button', {name: 'Ingresar a mi espacio', exact: true}).waitFor({timeout: 45000});
    await verifyPersistedCiphertext(restoredPage);
    await enterPassword(restoredPage, 'Contraseña local', recoveryVaultPassword);
    await restoredPage.getByRole('button', {name: 'Ingresar a mi espacio', exact: true}).click();
    await openPatients(restoredPage);
    assert(restorePhases.includes('NUTRI_QA sqlite configure-complete'), 'Restored vault did not authenticate SQLite');
    await restoredPage.getByText(syntheticPatient, {exact: false}).first().waitFor({timeout: 45000});
    assert.equal(await restoredPage.getByText(sentinelFirstName + ' ' + syntheticLastName, {exact: false}).count(), 0);
    console.log('Encrypted backup restored into independent vault and patient recovered after offline restart');
    // The restored record counts toward the free tier even after reopening.
    await createPatient(restoredPage, 'QA_DOS', syntheticLastName);
    await createPatient(restoredPage, 'QA_TRES', syntheticLastName);
    await startNewPatient(restoredPage);
    await enterText(restoredPage, 'Nombre', 'QA_CUATRO');
    await enterText(restoredPage, 'Apellido', syntheticLastName);
    await restoredPage.getByRole('button', {name: 'Crear paciente', exact: true}).click();
    await restoredPage.getByText('Ya tenés 3 pacientes activos', {exact: false})
      .first().waitFor({timeout: 15000});
    await restoredPage.getByRole('button', {name: 'Volver a la ficha', exact: true}).click();
    await restoredPage.close();
    const verify = await recoveryContext.newPage();
    activePage = verify;
    observe(verify);
    await verify.goto(origin + '/', {waitUntil: 'load', timeout});
    await enterPassword(verify, 'Contraseña local', recoveryVaultPassword);
    await verify.getByRole('button', {name: 'Ingresar a mi espacio', exact: true}).click();
    await openPatients(verify);
    for (const first of [syntheticFirstName, 'QA_DOS', 'QA_TRES']) {
      await verify.getByText(first + ' ' + syntheticLastName, {exact: false}).first().waitFor({timeout: 15000});
    }
    assert.equal(await verify.getByText('QA_CUATRO', {exact: false}).count(), 0);
    console.log('Free tier verified offline: three saved, fourth blocked, original three retained after restart');
    await openSettings(verify);
    await verify.mouse.wheel(0, -3000);
    await verify.waitForTimeout(400);
    const logout = verify.getByRole('button', {name: 'Cerrar sesión', exact: true});
    await logout.click();
    await verify.getByRole('button', {name: 'Cancelar', exact: true}).click();
    await logout.click();
    await verify.getByRole('button', {name: 'Cerrar y bloquear', exact: true}).click();
    await verify.getByRole('button', {name: 'Ingresar a mi espacio', exact: true}).waitFor({timeout: 45000});
    assert.equal(await verify.getByText(syntheticPatient, {exact: false}).count(), 0);
    const lockedButton = name => verify.getByRole('button', {name, exact: true});
    await lockedButton('Olvidé mi contraseña').click();
    await lockedButton('Cancelar').click();
    await lockedButton('Olvidé mi contraseña').click();
    await lockedButton('Crear espacio nuevo').click();
    await lockedButton('Comenzar gratis').waitFor({timeout: 45000});
    await lockedButton('Volver al espacio anterior').click();
    await lockedButton('Ingresar a mi espacio').waitFor({timeout: 45000});
    console.log('Offline recovery cancelled, new slot selected, original vault selected again');
    await enterPassword(verify, 'Contraseña local', recoveryVaultPassword);
    await verify.getByRole('button', {name: 'Ingresar a mi espacio', exact: true}).click();
    await openPatients(verify);
    for (const first of [syntheticFirstName, 'QA_DOS', 'QA_TRES']) {
      await verify.getByText(first + ' ' + syntheticLastName, {exact: false}).first().waitFor({timeout: 15000});
    }
    console.log('Offline sign-out cancelled, confirmed, locked, and reopened with all three patients');
    // Simulate resuming a suspended tab past the deadline while offline.
    await verify.evaluate(() => {
      const realNow = Date.now.bind(Date);
      Date.now = () => realNow() + 16 * 60000;
      document.dispatchEvent(new Event('visibilitychange'));
    }).catch(error => { if (!/context was destroyed/.test(error.message)) throw error; });
    await lockedButton('Ingresar a mi espacio').waitFor({timeout:45000});
    assert.equal(await verify.getByText(syntheticPatient, {exact:false}).count(), 0);
    console.log('Idle lock verified offline after simulated suspension');
    checkRecovery(7);
    await recoveryContext.close();
    assert.equal(external.length, 0, 'Unexpected external request during full offline workflow: ' + external.join(', '));
  } catch (error) {
    if (activePage && !activePage.isClosed()) {
      // Test context contains synthetic fixtures only. Never log input values.
      const ui = await activePage.locator('body').ariaSnapshot().catch(() => 'unavailable');
      console.log('Vault UI state:', ui.replace(/^([ \t]*- textbox(?: "[^"]*")?):.*$/gm, '$1: [redacted]').replaceAll(password, '[redacted]').replaceAll('incorrect-password', '[redacted]').replaceAll(backupPassword, '[redacted]').replaceAll(wrongBackupPassword, '[redacted]').replaceAll(recoveryVaultPassword, '[redacted]'));
      await activePage.screenshot({path: '/tmp/nutri-browser/vault-smoke-failure.png'}).catch(() => {});
    }
    throw error;
  } finally {
    await browser.close();
  }
})().catch(error => { console.error(error); process.exitCode = 1; });
