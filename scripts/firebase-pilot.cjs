'use strict';
// Operator only. The PowerShell wrapper restores the local dotenv after deployment.
const fs=require('node:fs');
const {join}=require('node:path');
const crypto=require('node:crypto');
const core=require('../functions/lib/license_core');
const read=n=>fs.readFileSync(join(require('node:os').homedir(),'Nutri-Dodo-LIVE',n),'utf8').replace(/^\uFEFF/,'').trim();
const product='pdt_0NuzyzqOzYLoq6nOs3HEt';
const url='https://us-central1-nutrikuaa-nutri.cloudfunctions.net/nutriLicense';
const origin='https://nutri.nutrikuaa.com';
let step='configuracion local';
function check(ok){if(!ok)throw Error();}
async function run(){
  const cfg=JSON.parse(read('dart-defines-pending.json'));
  check(cfg.NUTRI_DODO_PRODUCT_ID===product && cfg.NUTRI_LICENSE_SERVICE_URL===url);
  const pub=crypto.createPublicKey(read('signing-private.pem'));
  check(pub.asymmetricKeyType==='ed25519' && Buffer.from(pub.export({format:'jwk'}).x,'base64url').toString('base64')===cfg.NUTRI_LICENSE_PUBLIC_KEY_BASE64);
  const secret=read('license-hash-secret.txt');
  check(secret.length>=32);
  step='usar la misma clave piloto UUID';
  check(!process.stdin.isTTY);
  const key=fs.readFileSync(0,'utf8').trim();
  check(/^[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}$/i.test(key));
  const hash=core.licenseHash(secret,key);
  if(process.argv[2]==='prepare'){
    step='configurar piloto';
    const path=join(__dirname,'../functions/.env.nutrikuaa-nutri');
    const env=fs.readFileSync(path,'utf8').replace(/^\uFEFF/,'');
    const names=['NUTRI_DODO_PRODUCT_ID','NUTRI_DODO_ENVIRONMENT','NUTRI_ALLOW_LIVE_DODO','NUTRI_LICENSE_PILOT','NUTRI_ALLOWED_ORIGINS'];
    const lines=env.split(/\r?\n/).filter(l=>!names.includes(l.replace(/^\s*export\s+/,'').split('=')[0].trim()));
    lines.push(...[product,'live','true',(Date.now()+7200000)+'_'+hash,origin+',https://nutrikuaa-nutri.web.app,http://127.0.0.1:18766'].map((val,i)=>names[i]+'='+val));
    fs.writeFileSync(path,lines.join('\n')+'\n');
    console.log('Piloto de Nutri limitado a una licencia durante 2 horas.');
    return;
  }
  check(process.argv[2]==='verify');
  const installation='nutri_firebase_pilot_01';
  async function call(action,license=key){
    step='Firebase '+action;
    const r=await fetch(url,{method:'POST',redirect:'error',signal:AbortSignal.timeout(40000),
      headers:{Origin:origin,'Content-Type':'application/json'},
      body:JSON.stringify({action,license_key:license,installation_id:installation})});
    step+=' HTTP '+r.status;
    const data=await r.json();
    if(['PILOT_CLOSED','PILOT_ONLY','LIVE_DISABLED','INVALID_TARGET','ACTIVATION_UNCERTAIN','ORIGIN_NOT_ALLOWED','RATE_LIMITED'].includes(data.code))step+=' '+data.code;
    if(license!==key){check(r.status===403 && data.code==='PILOT_ONLY');return;}
    check(r.status===200);
    return data;
  }
  function verify(data){
    step='firma o contenido del permiso Premium';
    const p=core.verifyEntitlement(data.token,pub.export({format:'pem',type:'spki'}));
    check(p && p.product_id===product && p.tier==='premium' && p.installation_id===installation && p.iss==='nutrikuaa-solutions' && p.instance_id);
    return p.instance_id;
  }
  await call('validate','synthetic_pilot_denied');
  console.log('OK acceso restringido.');
  const a=await call('activate');
  try {
    const instance=verify(a);
    check(instance===a.instance_id);
    const b=await call('validate');
    check(b.valid && verify(b)===instance);
    console.log('OK Firebase, Dodo LIVE y firma Premium de Nutri.');
  } finally {
    const prev=step;
    const d=await call('deactivate');
    check(d.deactivated===true);
    console.log('Instancia piloto liberada.');
    step=prev;
  }
}
run().catch(()=>{console.error('DETENIDO - '+step+'. Revisar instancias antes de repetir.');process.exitCode=1;});
