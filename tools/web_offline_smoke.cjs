'use strict';
const assert = require('node:assert/strict');
const { chromium } = require('playwright');
const origin = 'http://127.0.0.1:8080';

(async () => {
  const browser = await chromium.launch({ headless: true });
  try {
    const context = await browser.newContext();
    const page = await context.newPage();
    const external = [];
    page.on('request', req => {
      if (/^https?:/.test(req.url()) && !req.url().startsWith(origin + '/')) external.push(req.url());
    });
    await page.goto(origin + '/', { waitUntil: 'load', timeout: 120000 });
    await page.waitForFunction(() => window.nutriPwaStatus?.offlineReady === true, {timeout: 180000}, {timeout: 180000});
    await page.waitForSelector('flutter-view, flt-glass-pane', { timeout: 120000 });
    assert.equal(external.length, 0, 'Unexpected external startup request: ' + external.join(', '));
    await page.close();
    await context.setOffline(true);
    const offlinePage = await context.newPage();
    await offlinePage.goto(origin + '/', { waitUntil: 'load', timeout: 120000 });
    await offlinePage.waitForSelector('flutter-view, flt-glass-pane', { timeout: 120000 });
    const results = await offlinePage.evaluate(async () => {
      const paths = ['sqlite3.wasm', 'sqflite_sw.js', 'assets/assets/data/nutrikuaa_foods.db', 'assets/assets/data/food_db_manifest.json'];
      return Promise.all(paths.map(async path => {
        const response = await fetch(path);
        return { path, ok: response.ok, bytes: (await response.arrayBuffer()).byteLength };
      }));
    });
    for (const item of results) assert(item.ok && item.bytes > 0, 'Missing offline asset: ' + item.path);
    console.log('Offline cold navigation and bundled SQLite resources: OK');
  } finally {
    await browser.close();
  }
})().catch(error => { console.error(error); process.exitCode = 1; });
