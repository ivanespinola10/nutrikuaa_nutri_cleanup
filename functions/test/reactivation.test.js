'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const { generateKeyPairSync } = require('node:crypto');
const { readFileSync } = require('node:fs');
const { runInNewContext } = require('node:vm');
const core = require('../lib/license_core');

function fixture() {
  const keys = generateKeyPairSync('ed25519');
  const params = {
    NUTRI_DODO_ENVIRONMENT: 'test', NUTRI_ALLOW_LIVE_DODO: false,
    NUTRI_DODO_PRODUCT_ID: 'pdt_fixture', NUTRI_LICENSE_HASH_SECRET: 'x'.repeat(64),
    NUTRI_LICENSE_SIGNING_PRIVATE_KEY_PEM: keys.privateKey.export({ format:'pem', type:'pkcs8' }),
  };
  const param = k => ({ value: () => params[k] });
  const rows = new Map();
  const read = async id => ({ exists: rows.has(id), data: () => rows.get(id) });
  const write = (id, value) => rows.set(id, { ...rows.get(id), ...value });
  const db = {
    collection: name => ({ doc: key => {
      const id = name + key;
      return { id, get: () => read(id), set: async value => write(id, value) };
    }}),
    runTransaction: fn => fn({ get: ref => read(ref.id), set: (ref, value) => write(ref.id, value) }),
  };
  const deps = {
    'firebase-admin/app': { initializeApp() {} },
    'firebase-admin/firestore': { getFirestore: () => db, FieldValue: { serverTimestamp: Date.now, delete: () => undefined } },
    'firebase-functions/v2/https': { onRequest: (_, fn) => fn },
    'firebase-functions/params': { defineSecret: param, defineString: param, defineBoolean: param },
    'firebase-functions/logger': { error: assert.fail },
    './lib/license_core': core, './lib/license_policy': require('../lib/license_policy'),
  };
  const calls = [];
  const service = {};
  let reply = { valid:true };
  const fetch = async (url, opts) => {
    const path = new URL(url).pathname;
    calls.push(path);
    if (path === '/licenses/activate') {
      return new Response(JSON.stringify({ id:'instance1', license_key_id:'license1',
        product:{product_id:params.NUTRI_DODO_PRODUCT_ID} }), { status:201 });
    }
    assert.equal(JSON.parse(opts.body).license_key_instance_id, 'instance1');
    return new Response(JSON.stringify(reply));
  };
  runInNewContext(readFileSync(require.resolve('../index.js'),'utf8'), {
    exports:service, require: name => deps[name], process:{env:{}}, fetch,
    AbortController, setTimeout, clearTimeout,
  });
  async function call(action='activate') {
    const res = { set(){}, status(code){ this.code=code; return this; }, json(body){ this.body=body; } };
    await service.nutriLicense({headers:{},method:'POST',body:{
      action, license_key:'synthetic-key', installation_id:'synthetic_installation_1',
    }},res);
    return res;
  }
  return { call, calls, params, respond: result => { reply=result; }, keys };
}

test('repeat activation validates the same slot and rejects a revoked key', async () => {
  const f=fixture();
  assert.equal((await f.call()).code,200);
  const second=await f.call();
  assert.equal(second.body.idempotent,true);
  assert.ok(core.verifyEntitlement(second.body.token,f.keys.publicKey.export({type:'spki',format:'pem'})));
  f.respond({valid:false});
  const denied=await f.call();
  assert.equal(denied.body.code,'LICENSE_INVALID');
  assert.equal(denied.body.token,undefined);
  assert.deepEqual(f.calls,['/licenses/activate','/licenses/validate','/licenses/validate']);
});

test('incomplete validation leaves slot intact and returns no token', async () => {
  const f=fixture();
  await f.call();
  f.respond({});
  const error=await f.call();
  assert.equal(error.code,503);
  assert.equal(error.body.token,undefined);
  f.respond({valid:true});
  assert.equal((await f.call()).body.idempotent,true);
  assert.equal(f.calls.filter(x=>x==='/licenses/activate').length,1);
});

test('disabled live mode never contacts provider', async () => {
  const f=fixture();
  f.params.NUTRI_DODO_ENVIRONMENT='live';
  assert.equal((await f.call()).body.code,'LIVE_DISABLED');
  assert.deepEqual(f.calls,[]);
});
