'use strict';

const crypto = require('node:crypto');

function base64UrlEncode(value) {
  return Buffer.from(value).toString('base64url');
}

function base64UrlDecode(value) {
  return Buffer.from(value, 'base64url');
}

function hmacHex(secret, ...parts) {
  return crypto
    .createHmac('sha256', secret)
    .update(parts.join('\u001f'), 'utf8')
    .digest('hex');
}

function licenseHash(secret, licenseKey) {
  return hmacHex(secret, 'license', licenseKey.trim());
}

function activationRecordId(secret, licenseKey, installationId) {
  return hmacHex(
    secret,
    'activation',
    licenseKey.trim(),
    installationId.trim(),
  );
}

function dodoBaseUrl(environment, allowLive) {
  const normalized = String(environment || 'test').trim().toLowerCase();
  if (normalized === 'test' || normalized === 'sandbox') {
    return 'https://test.dodopayments.com';
  }
  if (normalized === 'live' || normalized === 'production') {
    if (!allowLive) {
      throw new Error('Dodo live environment is disabled.');
    }
    return 'https://live.dodopayments.com';
  }
  throw new Error(`Unsupported Dodo environment: ${environment}`);
}

function entitlementPayload({
  productId,
  licenseKeyId,
  instanceId,
  installationId,
  issuedAt = new Date(),
}) {
  return {
    v: 1,
    iss: 'nutrikuaa-solutions',
    product_id: productId,
    tier: 'premium',
    license_key_id: licenseKeyId,
    instance_id: instanceId,
    installation_id: installationId,
    issued_at: issuedAt.toISOString(),
  };
}

function signEntitlement(payload, privateKeyPem) {
  const payloadSegment = base64UrlEncode(
    Buffer.from(JSON.stringify(payload), 'utf8'),
  );
  const signature = crypto.sign(
    null,
    Buffer.from(payloadSegment, 'utf8'),
    crypto.createPrivateKey(privateKeyPem),
  );
  return `${payloadSegment}.${base64UrlEncode(signature)}`;
}

function decodeEntitlement(token) {
  const parts = String(token || '').split('.');
  if (parts.length !== 2) {
    throw new Error('Invalid entitlement token format.');
  }
  const payload = JSON.parse(base64UrlDecode(parts[0]).toString('utf8'));
  return { payload, payloadSegment: parts[0], signature: base64UrlDecode(parts[1]) };
}

function verifyEntitlement(token, publicKeyPem) {
  const decoded = decodeEntitlement(token);
  const valid = crypto.verify(
    null,
    Buffer.from(decoded.payloadSegment, 'utf8'),
    crypto.createPublicKey(publicKeyPem),
    decoded.signature,
  );
  return valid ? decoded.payload : null;
}

module.exports = {
  activationRecordId,
  base64UrlDecode,
  base64UrlEncode,
  decodeEntitlement,
  dodoBaseUrl,
  entitlementPayload,
  licenseHash,
  signEntitlement,
  verifyEntitlement,
};
