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

test('idle warning, real activity, suspended tab and expired input', () => {
  for (const wake of ['visibilitychange','keydown','pageshow']) {
    let now = 0, warned = false, cleared = false, reloads = 0, timer;
    const handlers = {};
    const window = {addEventListener:(key, handler)=>handlers[key]=handler,
      location:{reload:()=>{assert(cleared);reloads++;}}};
    const document = {hidden:false,
      createElement:()=>({style:{},setAttribute(){},remove(){warned=false;}}),
      body:{append(){warned=true;},replaceChildren(){cleared=true;}}};
    const code = require('node:fs').readFileSync('web/nutri_vault.js','utf8');
    vm.runInNewContext(code+'\nheld=true;', {window,document,Date:{now:()=>now},
      performance:{now:()=>now}, setInterval:fn=>timer=fn});
    window.nutriStartIdleLock();
    now=840000; timer(); assert(warned);
    handlers.keydown({type:'keydown',isTrusted:true}); assert(!warned);
    now+=899999; timer(); assert.equal(reloads,0);
    now+=1; handlers[wake]({type:wake,isTrusted:true,stopImmediatePropagation(){}});
    assert.equal(reloads,1);
  }
});
