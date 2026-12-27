'use strict';

// Local preparation only. No requests to Firebase or Dodo. No deployment.
const fs = require('node:fs');
const path = require('node:path');
const os = require('node:os');
const crypto = require('node:crypto');
const root = path.resolve(__dirname, '..');
const config = JSON.parse(fs.readFileSync(path.join(root, 'config/dodo_live_pending.json'), 'utf8'));
const project = 'nutrikuaa-nutri';
const liveProduct = 'pdt_0NuzyzqOzYLoq6nOs3HEt';
const qaPublic = '1PhTYPNfXqtV+9/Bn3uCbVXmZ/skLSFDkY/Yat4IQfs=';
if (config.NUTRI_DODO_PRODUCT_ID !== liveProduct ||
    config.NUTRI_DODO_ENVIRONMENT !== 'live' ||
    config.NUTRI_ALLOW_LIVE_DODO !== 'false' ||
    config.NUTRI_PRODUCTION !== 'false' ||
    config.NUTRI_DODO_LOOPBACK_QA !== 'false') {
  throw Error('Configuracion LIVE inesperada. Se detiene.');
}
const projectConfig = JSON.parse(fs.readFileSync(path.join(root, '.firebaserc'), 'utf8'));
if (projectConfig.projects?.default !== project) throw Error('Proyecto incorrecto. Se detiene.');
const dir = path.join(os.homedir(), 'Nutri-Dodo-LIVE');
const privateFile = path.join(dir, 'signing-private.pem');
const hashFile = path.join(dir, 'license-hash-secret.txt');
const definesFile = path.join(dir, 'dart-defines-pending.json');
const envFile = path.join(root, 'functions', '.env.' + project);
const params = 'NUTRI_DODO_PRODUCT_ID=' + liveProduct + '\n' +
  'NUTRI_DODO_ENVIRONMENT=live\n' +
  'NUTRI_ALLOW_LIVE_DODO=false\n' +
  'NUTRI_ALLOWED_ORIGINS=https://nutri.nutrikuaa.com,https://nutrikuaa-nutri.web.app\n';
if (fs.existsSync(envFile) && fs.readFileSync(envFile, 'utf8').replace(/\r\n/g, '\n') !== params) {
  throw Error('Ya existe otra configuracion del proyecto. Se conserva sin cambios.');
}
const secretFiles = [privateFile, hashFile];
const existing = secretFiles.filter(file => fs.existsSync(file)).length;
if (existing === 1) throw Error('Configuracion de claves incompleta. No se sobrescribe nada.');
if (existing === 0) {
  if (!process.argv.includes('--init')) {
    throw Error('Antes de generar claves, verifica que los dos secretos de produccion no existen en Firebase. Solo para una primera configuracion usa --init.');
  }
  fs.mkdirSync(dir, {recursive: true, mode: 0o700});
  const pair = crypto.generateKeyPairSync('ed25519');
  fs.writeFileSync(privateFile, pair.privateKey.export({type:'pkcs8',format:'pem'}), {flag:'wx',mode:0o600});
  fs.writeFileSync(hashFile, crypto.randomBytes(32).toString('hex'), {flag:'wx',mode:0o600});
}
const privateKey = crypto.createPrivateKey(fs.readFileSync(privateFile));
const hash = fs.readFileSync(hashFile, 'utf8');
if (privateKey.asymmetricKeyType !== 'ed25519' || !/^[0-9a-f]{64}$/.test(hash)) throw Error('Claves locales invalidas.');
const publicKey = Buffer.from(crypto.createPublicKey(privateKey).export({format:'jwk'}).x, 'base64url').toString('base64');
if (publicKey === qaPublic) throw Error('Se detecto la clave QA. No se permite reutilizarla.');
const defines = JSON.stringify({...config, NUTRI_LICENSE_PUBLIC_KEY_BASE64: publicKey}, null, 2) + '\n';
if (fs.existsSync(definesFile) && fs.readFileSync(definesFile, 'utf8') !== defines) {
  throw Error('Ya existe otra configuracion de compilacion. Se conserva.');
}
if (!fs.existsSync(definesFile)) fs.writeFileSync(definesFile, defines, {flag:'wx',mode:0o600});
if (!fs.existsSync(envFile)) fs.writeFileSync(envFile, params, {flag:'wx',mode:0o600});
console.log('Nutri LIVE preparado. Ventas y despliegue deshabilitados.');
console.log('Clave PUBLICA (se puede compartir): ' + publicKey);
console.log('Conservar las claves privadas en el directorio local ' + dir + '. No compartirlas ni subirlas a Git.');
