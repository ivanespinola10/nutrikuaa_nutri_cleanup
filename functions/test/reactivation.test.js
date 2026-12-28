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
    assert.equal(new URL(url).origin, params.NUTRI_DODO_ENVIRONMENT === 'live'
      ? 'https://live.dodopayments.com' : 'https://test.dodopayments.com');
    const path = new URL(url).pathname;
    calls.push(path);
    if (path === '/licenses/activate') {
      return new Response(JSON.stringify({ id:'instance1', license_key_id:'license1',
        product:{product_id:params.providerProduct || params.NUTRI_DODO_PRODUCT_ID} }), { status:201 });
    }
    assert.equal(JSON.parse(opts.body).license_key_instance_id, 'instance1');
    return new Response(JSON.stringify(reply));
  };
  runInNewContext(readFileSync(require.resolve('../index.js'),'utf8'), {
    exports:service, require: name => deps[name], process:{env:{}}, fetch,
    AbortController, setTimeout, clearTimeout,
  });
  async function call(action='activate',origin) {
    const res = { set(){}, status(code){ this.code=code; return this; }, json(body){ this.body=body; } };
    await service.nutriLicense({headers:{origin},method:'POST',body:{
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

test('LIVE simulation: origin, product, signature, one slot, release and denial', async () => {
  const f = fixture();
  const origin = 'https://nutri.nutrikuaa.com';
  const product = 'pdt_0NuzyzqOzYLoq6nOs3HEt';
  Object.assign(f.params, {
    NUTRI_DODO_ENVIRONMENT:'live', NUTRI_ALLOW_LIVE_DODO:true,
    NUTRI_ALLOWED_ORIGINS:origin, NUTRI_DODO_PRODUCT_ID:'pdt_wrong',
  });
  const call = action => f.call(action, origin);
  assert.equal((await call('activate')).body.code, 'INVALID_TARGET');
  f.params.NUTRI_DODO_PRODUCT_ID = product;
  assert.equal((await f.call('activate','https://localhost')).code,403);
  assert.deepEqual(f.calls,[]);
  const hash=core.licenseHash(f.params.NUTRI_LICENSE_HASH_SECRET,'synthetic-key');
  for(const config of [undefined,'bad',(Date.now()-1000)+'_'+hash]){
    f.params.NUTRI_LICENSE_PILOT=config;
    assert.equal((await call('activate')).body.code,'PILOT_CLOSED');
  }
  const prefix=(Date.now()+60000)+'_';
  f.params.NUTRI_LICENSE_PILOT=prefix+'a'.repeat(64);
  for(const action of ['activate','validate','deactivate']){
    assert.equal((await call(action)).body.code,'PILOT_ONLY');
  }
  assert.deepEqual(f.calls,[]);
  f.params.NUTRI_LICENSE_PILOT=prefix+hash;
  const first = await call('activate');
  assert.equal(first.code,200);
  const pub = f.keys.publicKey.export({type:'spki',format:'pem'});
  const payload = core.verifyEntitlement(first.body.token,pub);
  assert.equal(payload.product_id,product);
  assert.equal(payload.installation_id,'synthetic_installation_1');
  assert.equal(payload.tier,'premium');
  assert.equal((await call('activate')).body.idempotent,true);
  assert.equal((await call('validate')).body.valid,true);
  assert.equal((await call('deactivate')).body.deactivated,true);
  assert.equal((await call('deactivate')).body.already_inactive,true);
  const after = await call('validate');
  assert.equal(after.code,404);
  assert.equal(after.body.token,undefined);
  assert.deepEqual(f.calls,['/licenses/activate','/licenses/validate',
    '/licenses/validate','/licenses/deactivate']);
});

function publicFixture() {
  const f=fixture();
  Object.assign(f.params,{
    NUTRI_DODO_ENVIRONMENT:'live',NUTRI_ALLOW_LIVE_DODO:true,
    NUTRI_DODO_PRODUCT_ID:'pdt_0NuzyzqOzYLoq6nOs3HEt',
    NUTRI_ALLOWED_ORIGINS:'https://nutri.nutrikuaa.com,http://127.0.0.1:18766,https://nutrikuaa-nutri.web.app',
    NUTRI_LICENSE_PILOT:'off',NUTRI_PUBLIC_LICENSES:true,
  });
  return f;
}

const publicSite='https://nutri.nutrikuaa.com';
test('public release excludes pilot, other origins and disabled LIVE', async()=>{
  const f=publicFixture();
  for(const origin of [undefined, 'http://127.0.0.1:18766','https://nutrikuaa-nutri.web.app']){
    assert.equal((await f.call('activate',origin)).code,403);
  }
  f.params.NUTRI_LICENSE_PILOT='active';
  assert.equal((await f.call('activate',publicSite)).body.code,'ROLLOUT_CONFLICT');
  f.params.NUTRI_LICENSE_PILOT='off';
  f.params.NUTRI_ALLOW_LIVE_DODO=false;
  assert.equal((await f.call('activate',publicSite)).body.code,'LIVE_DISABLED');
  assert.deepEqual(f.calls,[]);
});

test('public release requires provider approval and rejects revoked licenses',async()=>{
  const f=publicFixture();
  const first=await f.call('activate',publicSite);
  assert.equal(first.code,200);
  assert.ok(core.verifyEntitlement(first.body.token,f.keys.publicKey.export({type:'spki',format:'pem'})));
  f.respond({valid:false});
  const revoked=await f.call('activate',publicSite);
  assert.equal(revoked.body.code,'LICENSE_INVALID');
  assert.equal(revoked.body.token,undefined);
});

test('public release returns wrong-product slot to Dodo and issues no token',async()=>{
  const f=publicFixture();
  f.params.providerProduct='pdt_other';
  const rejected=await f.call('activate',publicSite);
  assert.equal(rejected.body.code,'WRONG_PRODUCT');
  assert.equal(rejected.body.token,undefined);
  assert.deepEqual(f.calls,['/licenses/activate','/licenses/deactivate']);
});
