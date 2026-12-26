'use strict';

const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const test = require('node:test');

const {
  activationRecordId,
  dodoBaseUrl,
  entitlementPayload,
  licenseHash,
  signEntitlement,
  verifyEntitlement,
} = require('../lib/license_core');

test('activation identifiers are deterministic without storing the license key', () => {
  const secret = 'server-only-secret';
  const key = 'ABC-123';
  const installation = 'install-01';

  assert.equal(
    activationRecordId(secret, key, installation),
    activationRecordId(secret, key, installation),
  );
  assert.notEqual(
    activationRecordId(secret, key, installation),
    activationRecordId(secret, key, 'install-02'),
  );
  assert.notEqual(licenseHash(secret, key), key);
});

test('live Dodo endpoints stay disabled unless explicitly allowed', () => {
  assert.equal(dodoBaseUrl('test', false), 'https://test.dodopayments.com');
  assert.throws(() => dodoBaseUrl('live', false), /disabled/);
  assert.equal(dodoBaseUrl('live', true), 'https://live.dodopayments.com');
});

test('Ed25519 entitlement can be verified and rejects tampering', () => {
  const { privateKey, publicKey } = crypto.generateKeyPairSync('ed25519');
  const payload = entitlementPayload({
    productId: 'pdt_nutri',
    licenseKeyId: 'lic_1',
    instanceId: 'lki_1',
    installationId: 'install_1',
    issuedAt: new Date('2026-12-08T12:00:00.000Z'),
  });

  const token = signEntitlement(
    payload,
    privateKey.export({ type: 'pkcs8', format: 'pem' }),
  );
  const verified = verifyEntitlement(
    token,
    publicKey.export({ type: 'spki', format: 'pem' }),
  );

  assert.deepEqual(verified, payload);

  const [payloadPart, signaturePart] = token.split('.');
  const replacement = signaturePart[0] === 'A' ? 'B' : 'A';
  const tamperedSignature = replacement + signaturePart.slice(1);
  const tampered = `${payloadPart}.${tamperedSignature}`;
  assert.equal(
    verifyEntitlement(
      tampered,
      publicKey.export({ type: 'spki', format: 'pem' }),
    ),
    null,
  );
});
