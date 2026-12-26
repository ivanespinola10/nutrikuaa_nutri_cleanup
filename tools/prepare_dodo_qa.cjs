'use strict';
// Run ONLY in a dedicated QA checkout. Private material stays on this PC.
const fs = require('node:fs');
const path = require('node:path');
const crypto = require('node:crypto');
const root = path.resolve(__dirname, '..');
const functionsDir = path.join(root, 'functions');
const secretFile = path.join(functionsDir, '.secret.local');
const envFile = path.join(functionsDir, '.env.local');
const qaDir = path.join(root, '.nutri-dodo-qa');
const publicFile = path.join(qaDir, 'public-key.txt');
const checkout = 'https://test.checkout.dodopayments.com/buy/pdt_0NuwT0xNsZkAGtbRvBZPU?quantity=1';
const params = [
  'NUTRI_DODO_PRODUCT_ID=pdt_0NuwT0xNsZkAGtbRvBZPU',
  'NUTRI_DODO_ENVIRONMENT=test',
  'NUTRI_ALLOW_LIVE_DODO=false',
  'NUTRI_ALLOWED_ORIGINS=http://127.0.0.1:18765',
  '',
].join('\n');
const exists = [secretFile, envFile, publicFile].map(p => fs.existsSync(p));
if (exists.some(Boolean) && !exists.every(Boolean)) {
  throw Error('Configuracion parcial o existente. No se sobrescriben secretos; usa una copia QA limpia.');
}
if (!exists.some(Boolean)) {
  // Do not silently override pre-existing production dotenv configuration.
  if (fs.readdirSync(functionsDir).some(n => n === '.env' || n.startsWith('.env.'))) {
    throw Error('Hay configuracion Firebase existente. Usa una copia QA limpia.');
  }
  fs.mkdirSync(qaDir, { recursive: true, mode: 0o700 });
  const pair = crypto.generateKeyPairSync('ed25519');
  const privatePem = pair.privateKey.export({ type: 'pkcs8', format: 'pem' });
  const publicKey = pair.publicKey.export({ format: 'jwk' }).x;
  const publicBase64 = Buffer.from(publicKey, 'base64url').toString('base64');
  const secret = 'NUTRI_LICENSE_SIGNING_PRIVATE_KEY_PEM=' + JSON.stringify(privatePem) + '\n' +
    'NUTRI_LICENSE_HASH_SECRET=' + crypto.randomBytes(32).toString('hex') + '\n';
  fs.writeFileSync(secretFile, secret, { mode: 0o600, flag: 'wx' });
  fs.writeFileSync(envFile, params, { mode: 0o600, flag: 'wx' });
  fs.writeFileSync(publicFile, publicBase64 + '\n', { flag: 'wx' });
}
if (fs.readFileSync(envFile, 'utf8') !== params) throw Error('La configuracion TEST fue cambiada. No se inicia.');
const secretLine = fs.readFileSync(secretFile, 'utf8').split('\n')[0];
const prefix = 'NUTRI_LICENSE_SIGNING_PRIVATE_KEY_PEM=';
if (!secretLine.startsWith(prefix)) throw Error('Secreto QA invalido.');
const privateKey = crypto.createPrivateKey(JSON.parse(secretLine.slice(prefix.length)));
if (privateKey.asymmetricKeyType !== 'ed25519') throw Error('Clave QA invalida.');
const expected = Buffer.from(crypto.createPublicKey(privateKey).export({format:'jwk'}).x, 'base64url').toString('base64');
const actual = fs.readFileSync(publicFile,'utf8').trim();
if (actual !== expected) throw Error('Clave publica no coincide. No se inicia.');
const defines = {
 NUTRI_DODO_PRODUCT_ID: 'pdt_0NuwT0xNsZkAGtbRvBZPU',
 NUTRI_DODO_CHECKOUT_URL: checkout,
 NUTRI_LICENSE_SERVICE_URL: 'http://127.0.0.1:5001/demo-nutri-dodo/us-central1/nutriLicense',
 NUTRI_LICENSE_PUBLIC_KEY_BASE64: actual,
 NUTRI_DODO_ENVIRONMENT: 'test',
 NUTRI_ALLOW_LIVE_DODO: false,
 NUTRI_DODO_LOOPBACK_QA: true,
 NUTRI_PRODUCTION: false,
 NUTRI_PREMIUM_PREVIEW: false
};
fs.writeFileSync(path.join(qaDir, 'dart-defines.json'), JSON.stringify(defines,null,2)+'\n');
console.log('CLAVE PUBLICA QA (se puede compartir): ' + actual);
console.log('Los secretos permanecen en functions/.secret.local. Nunca los compartas.');
