'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const { acceptsOrigin, validTarget, sameTarget } = require('../lib/license_policy');
const qa = 'pdt_0NuwT0xNsZkAGtbRvBZPU';
const product = 'pdt_0NuzyzqOzYLoq6nOs3HEt';
test('live excludes QA product, emulator and missing flags', () => {
  assert.ok(validTarget('live', true, product, false));
  assert.ok(validTarget('test', false, qa, true));
  assert.ok(!validTarget('production', true, qa, false));
  assert.ok(!validTarget('live', true, product, true));
  assert.ok(!validTarget('live', false, product, false));
  assert.ok(!validTarget('sandbox', true, product, false));
  assert.ok(!validTarget('live', true, '', false));
  assert.ok(!validTarget('live', true, 'pdt_other_product', false));
});
test('cached licenses require matching product and scope', () => {
  const row = {product_id: product};
  assert.ok(sameTarget(row, product, 'test'));
  assert.ok(!sameTarget(row, product, 'live'));
  row.environment = 'live';
  assert.ok(sameTarget(row, product, 'production'));
  assert.ok(!sameTarget(row, qa, 'live'));
  assert.ok(!sameTarget(row, product, 'test'));
});
test('live browser requests require configured Nutri origin', () => {
  const local = 'http://127.0.0.1:18765';
  const site = 'https://nutri.nutrikuaa.com';
  const pilot='http://127.0.0.1:18766';
  assert.ok(!acceptsOrigin(pilot, [], 'live'));
  assert.ok(acceptsOrigin(pilot, [pilot], 'live'));
  assert.ok(!acceptsOrigin(pilot+'.example.com', [pilot], 'live'));
  assert.ok(acceptsOrigin(local, [], 'test'));
  assert.ok(!acceptsOrigin(local, [local], 'live'));
  assert.ok(!acceptsOrigin(site, [], 'live'));
  assert.ok(acceptsOrigin(site, [site], 'live'));
});
