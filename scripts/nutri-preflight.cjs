'use strict';
// Local operator tool. Default mode has no network access. Never pass keys as arguments.
const {readFileSync}=require('node:fs');
const {join}=require('node:path');
const {homedir}=require('node:os');
const crypto=require('node:crypto');
const product='pdt_0NuzyzqOzYLoq6nOs3HEt';
const folder=join(homedir(),'Nutri-Dodo-LIVE');
const read=name=>readFileSync(join(folder,name),'utf8').replace(/^\uFEFF/,'').trim();
let stage='configuracion local';
function check(ok,label){if(!ok) throw Error(label);}
async function main(){
  const cfg=JSON.parse(read('dart-defines-pending.json'));
  stage='producto o URL de Nutri';
  check(cfg.NUTRI_DODO_PRODUCT_ID===product);
  check(cfg.NUTRI_LICENSE_SERVICE_URL==='https://us-central1-nutrikuaa-nutri.cloudfunctions.net/nutriLicense');
  stage='firma Ed25519 o clave publica';
  const priv=crypto.createPrivateKey(read('signing-private.pem'));
  const pub=crypto.createPublicKey(priv);
  check(pub.asymmetricKeyType==='ed25519');
  const raw=Buffer.from(pub.export({format:'jwk'}).x,'base64url');
  check(raw.toString('base64')===cfg.NUTRI_LICENSE_PUBLIC_KEY_BASE64);
  const nonce=crypto.randomBytes(48);
  check(crypto.verify(null,nonce,pub,crypto.sign(null,nonce,priv)));
  stage='secreto de hash';
  check(read('license-hash-secret.txt').length>=32);
  console.log('OK Nutri: producto, servidor, firma y secreto local. Sin cambios en Firebase.');
  if(process.argv.length===2) return;
  stage='entrada de licencia piloto';
  check(process.argv.length===3 && ['--pilot','--validate-only'].includes(process.argv[2]) && !process.stdin.isTTY);
  const key=readFileSync(0,'utf8').trim();
  check(/^[\x21-\x7e]{4,256}$/.test(key));
  stage='Copiaste un identificador. Usa la clave de licencia de Nutri, no el ID.';
  check(!/^(lic|lki|pdt|cus|pay|bus|sub)_/i.test(key));
  stage='La clave parece estar oculta. Copia el valor completo desde Dodo.';
  check(!/^\*+$/.test(key) && !key.includes('...'));
  async function post(action,fields,status){
    let r;
    try { r=await fetch('https://live.dodopayments.com/licenses/'+action,{
      method:'POST',redirect:'error',signal:AbortSignal.timeout(15000),
      headers:{'Content-Type':'application/json'},
      body:JSON.stringify({license_key:key,...fields})
    }); } catch(e) {
      stage+=e.name==='TimeoutError'?' (tiempo agotado)':' (error de conexion)';
      throw e;
    }
    if(r.status!==status){
      stage+=' (HTTP '+r.status+')';
      throw Error();
    }
    if(action==='deactivate') return null;
    try {return await r.json();} catch(e){stage+=' (respuesta no JSON)';throw e;}
  }
  stage='consulta de validez Dodo LIVE. No se intento activar';
  const probe=await post('validate',{},200);
  if(probe?.valid===false) stage='Clave no valida en Dodo LIVE. No se intento activar';
  check(probe?.valid===true);
  console.log('OK Dodo LIVE: clave valida. Consulta sin activar ni verificar producto.');
  if(process.argv[2]==='--validate-only') return;
  stage='activacion Dodo. Revisar instancias en Dodo antes de repetir';
  const a=await post('activate',{name:'Nutri-pilot-'+crypto.randomUUID()},201);
  check(typeof a?.id==='string' && a.id);
  const fields={license_key_instance_id:a.id};
  try {
    stage='producto de la licencia';
    check(a.product?.product_id===product && a.license_key_id);
    stage='validacion Dodo';
    check((await post('validate',fields,200)).valid===true);
  } finally {
    const prev=stage;
    stage='liberacion de la instancia. Revisar en Dodo antes de repetir';
    await post('deactivate',fields,200);
    stage=prev;
    console.log('Instancia piloto liberada.');
  }
  console.log('OK Dodo LIVE: activacion, validacion y desactivacion. Sin cobro.');
}
main().catch(()=>{console.error('DETENIDO - '+stage);process.exitCode=1;});
