'use strict';
const assert = require('node:assert/strict');
const vm = require('node:vm');
const source = require('node:fs').readFileSync('web/nutri_pwa.js', 'utf8');
const { test } = require('node:test');

for (const [name, storage, expected] of [
  ['granted', {persisted: async () => true, persist: async () => true}, true],
  ['denied', {persisted: async () => false, persist: async () => false}, false],
  ['missing', undefined, null],
  ['blocked', {persisted: async () => { throw Error(); }, persist: async () => { throw Error(); }}, null],
]) {
  test(name, async () => {
    const window = {};
    vm.runInNewContext(source, {window, navigator: {storage}});
    for (const request of [false, true]) {
      assert.equal(await window.nutriStoragePersistence(request), expected);
      assert.equal(window.nutriPwaStatus.persisted, expected);
    }
  });
}
test('checking does not request permission', async () => {
  let requests = 0;
  const storage = {persisted: async () => false, persist: async () => { requests++; return true; }};
  const window = {};
  vm.runInNewContext(source, {window, navigator: {storage}});
  assert.equal(await window.nutriStoragePersistence(false), false);
  assert.equal(requests, 0);
  assert.equal(await window.nutriStoragePersistence(true), true);
  assert.equal(requests, 1);
});
