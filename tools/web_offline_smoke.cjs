'use strict';
const assert = require('node:assert/strict');
const { chromium } = require('playwright');
const origin = 'http://127.0.0.1:8080';
const password = 'synthetic-only-12-characters';
const timeout = 120000;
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
