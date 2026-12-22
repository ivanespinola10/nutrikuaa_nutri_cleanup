'use strict';
const assert = require('node:assert/strict');
const policy = require('../firebase.json').hosting.headers
  .find(rule => rule.source === '**').headers
  .find(header => /^Content-Security-Policy(-Report-Only)?$/i.test(header.key)).value;

module.exports = async function watchPolicy(context, origin = 'http://127.0.0.1:8080') {
  const errors = [];
  let documents = 0;
  context.on('response', response => {
    if (response.request().resourceType() !== 'document' ||
        !response.url().startsWith(origin + '/')) return;
    documents++;
    if (response.headers()['content-security-policy'] !== policy) errors.push('missing or changed CSP');
  });
  context.on('console', msg => {
    if (msg.text().startsWith('NUTRI_POLICY ')) {
      const directive = msg.text().split(' ')[1];
      errors.push(directive);
      console.error('Enforced policy violation:', directive);
    }
  });
  await context.addInitScript(() => {
    document.addEventListener('securitypolicyviolation', event => {
      console.error('NUTRI_POLICY ' + event.effectiveDirective);
    });
  });
  return count => {
    assert(documents >= count, 'Expected policy on every app navigation');
    assert.deepEqual(errors, [], 'Hosting CSP check failed');
    console.log('Enforced CSP verified on', documents, 'application navigations');
  };
};

// Playwright's waitForFunction evaluates a string inside the page.
// Keep unsafe-eval disabled and poll the public status from the test runner.
module.exports.waitForStatus = async function waitForStatus(page, field, minimum, timeout) {
  const end = Date.now() + timeout;
  while (Date.now() < end) {
    const value = await page.evaluate(key => window.nutriPwaStatus?.[key], field);
    if (value === minimum || (typeof value === 'number' && value >= minimum)) return;
    await page.waitForTimeout(200);
  }
  throw Error('PWA status timeout for ' + field);
};
