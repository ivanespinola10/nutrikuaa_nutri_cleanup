'use strict';
const assert = require('node:assert/strict');
const { chromium } = require('playwright');
const origin = 'http://127.0.0.1:8080';
const password = 'synthetic-only-12-characters';
const timeout = 120000;
function observe(page) {
  page.on('pageerror', e => console.error('Page error:', e.message));
  page.on('console', m => { if (m.type() === 'error') console.error(m.text()); });
  page.on('requestfailed', r => console.error('Request failed:', r.url(), r.failure()?.errorText));
}
(async () => {
  const browser = await chromium.launch({ headless: true });
  try {
    const context = await browser.newContext({ viewport: {width: 1440, height: 900} });
    const page = await context.newPage();
    observe(page);
    const external = [];
    context.on('request', req => {
      if (/^https?:/.test(req.url()) && !req.url().startsWith(origin + '/')) external.push(req.url());
    });
    await page.goto(origin + '/', { waitUntil: 'load', timeout });
    await page.waitForFunction(() => window.nutriPwaStatus?.offlineReady === true, null, {timeout: 180000});
    await page.getByRole('textbox', {name: 'Contraseña local', exact: true}).fill(password, {timeout});
    await page.getByRole('textbox', {name: 'Confirmar contraseña local', exact: true}).fill(password);
    await page.getByRole('button', {name: 'Crear y continuar'}).click();
    await page.getByRole('button', {name: 'Empezar gratis'}).waitFor({timeout});
    console.log('New encrypted vault opened; local access gate rendered');
    await page.close();
    await context.setOffline(true);
    const offlinePage = await context.newPage();
    observe(offlinePage);
    await offlinePage.goto(origin + '/', { waitUntil: 'load', timeout });
    await offlinePage.getByRole('textbox', {name: 'Contraseña local', exact: true}).fill('incorrect-password', {timeout});
    await offlinePage.getByRole('button', {name: 'Desbloquear', exact: true}).click();
    await offlinePage.getByText('No se pudo desbloquear.', {exact: false}).waitFor({timeout});
    await offlinePage.getByRole('textbox', {name: 'Contraseña local', exact: true}).fill(password);
    await offlinePage.getByRole('button', {name: 'Desbloquear', exact: true}).click();
    await offlinePage.getByRole('button', {name: 'Empezar gratis'}).waitFor({timeout});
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
  } finally {
    await browser.close();
  }
})().catch(error => { console.error(error); process.exitCode = 1; });
