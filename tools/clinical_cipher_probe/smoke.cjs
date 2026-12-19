'use strict';
const assert = require('node:assert/strict');
const { chromium } = require('playwright');
(async () => {
  const browser = await chromium.launch({ headless: true });
  try {
    const context = await browser.newContext();
    for (const phase of ['create', 'wrong', 'reopen']) {
      const page = await context.newPage();
      page.on('pageerror', error => console.error('Page error:', error.message));
      await page.goto('http://127.0.0.1:8091/?phase=' + phase);
      await page.waitForFunction(() => /^(PASS|FAIL):/.test(document.body.textContent), null, {timeout: 120000});
      assert.equal(await page.locator('body').innerText(), 'PASS:' + phase);
      console.log('Clinical cipher probe:', phase, 'OK');
      await page.close();
    }
  } finally {
    await browser.close();
  }
})().catch(error => { console.error(error); process.exitCode = 1; });
