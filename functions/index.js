'use strict';

const { initializeApp } = require('firebase-admin/app');
const { FieldValue, getFirestore } = require('firebase-admin/firestore');
const { onRequest } = require('firebase-functions/v2/https');
const {
  defineBoolean,
  defineSecret,
  defineString,
} = require('firebase-functions/params');
const logger = require('firebase-functions/logger');

const {
  activationRecordId,
  dodoBaseUrl,
  entitlementPayload,
  licenseHash,
  signEntitlement,
} = require('./lib/license_core');

const { liveMode, acceptsOrigin, validTarget, sameTarget } = require('./lib/license_policy');

function checkRecord(record) {
  if (!sameTarget(record, productId.value().trim(), dodoEnvironment.value())) {
    throw new HttpError(403, 'WRONG_PRODUCT', 'Activation belongs to a different product or environment.');
  }
}

initializeApp();
const db = getFirestore();

const signingPrivateKey = defineSecret('NUTRI_LICENSE_SIGNING_PRIVATE_KEY_PEM');
const hashSecret = defineSecret('NUTRI_LICENSE_HASH_SECRET');

const productId = defineString('NUTRI_DODO_PRODUCT_ID');
const dodoEnvironment = defineString('NUTRI_DODO_ENVIRONMENT', {
  default: 'test',
});
const allowLive = defineBoolean('NUTRI_ALLOW_LIVE_DODO', {
  default: false,
});
// Public release requires explicit opt-in and a disabled pilot.
const publicLicenses = defineBoolean('NUTRI_PUBLIC_LICENSES', { default: false });
const pilot = defineString('NUTRI_LICENSE_PILOT', { default: 'off' });
const allowedOrigins = defineString('NUTRI_ALLOWED_ORIGINS', {
  default:
    'https://nutri.nutrikuaa.com,https://nutrikuaa-nutri.web.app,http://localhost:8080',
});

const ACTIVATION_COLLECTION = '_license_activations';
const RATE_COLLECTION = '_license_rate_limits';
const RATE_WINDOW_MS = 10 * 60 * 1000;
const RATE_LIMIT = 8;

class HttpError extends Error {
  constructor(status, code, message) {
    super(message);
    this.status = status;
    this.code = code;
  }
}

function setCors(req, res) {
  const origin = req.headers.origin;
  if (publicLicenses.value() === true &&
      (!liveMode(dodoEnvironment.value()) || origin !== 'https://nutri.nutrikuaa.com')) return false;
  if (!origin) return true;

  const configured = allowedOrigins
    .value()
    .split(',')
    .map((value) => value.trim())
    .filter(Boolean);
  if (!acceptsOrigin(origin, configured, dodoEnvironment.value())) return false;

  res.set('Access-Control-Allow-Origin', origin);
  res.set('Vary', 'Origin');
  res.set('Access-Control-Allow-Headers', 'Content-Type');
  res.set('Access-Control-Allow-Methods', 'POST, OPTIONS');
  return true;
}

function normalizeRequest(body) {
  const action = String(body?.action || '').trim().toLowerCase();
  const licenseKey = String(body?.license_key || '').trim();
  const installationId = String(body?.installation_id || '').trim();

  if (!['activate', 'validate', 'deactivate'].includes(action)) {
    throw new HttpError(400, 'INVALID_ACTION', 'Unsupported license action.');
  }
  if (licenseKey.length < 4 || licenseKey.length > 256) {
    throw new HttpError(400, 'INVALID_LICENSE_KEY', 'License key is invalid.');
  }
  if (!/^[A-Za-z0-9_-]{16,128}$/.test(installationId)) {
    throw new HttpError(
      400,
      'INVALID_INSTALLATION_ID',
      'Installation identifier is invalid.',
    );
  }
  return { action, licenseKey, installationId };
}

async function enforceRateLimit(hash) {
  const ref = db.collection(RATE_COLLECTION).doc(hash);
  const now = Date.now();

  await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    const data = snap.exists ? snap.data() : null;
    const windowStartedAt = Number(data?.window_started_at_ms || 0);
    const withinWindow = now - windowStartedAt < RATE_WINDOW_MS;
    const count = withinWindow ? Number(data?.count || 0) : 0;

    if (count >= RATE_LIMIT) {
      throw new HttpError(
        429,
        'RATE_LIMITED',
        'Too many license attempts. Try again later.',
      );
    }

    tx.set(
      ref,
      {
        count: count + 1,
        window_started_at_ms: withinWindow ? windowStartedAt : now,
        updated_at: FieldValue.serverTimestamp(),
      },
      { merge: true },
    );
  });
}

async function dodoRequest(path, payload, expectedStatus) {
  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), 15000);
  let response;

  try {
    response = await fetch(`${dodoBaseUrl(dodoEnvironment.value(), allowLive.value())}${path}`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify(payload),
      signal: controller.signal,
    });
  } catch (error) {
    const code = error?.name === 'AbortError' ? 'DODO_TIMEOUT' : 'DODO_NETWORK';
    throw new HttpError(
      503,
      code,
      'The license provider could not be reached safely.',
    );
  } finally {
    clearTimeout(timeout);
  }

  let json = {};
  try {
    const text = await response.text();
    json = text ? JSON.parse(text) : {};
  } catch (_) {
    json = {};
  }

  if (response.status !== expectedStatus) {
    throw new HttpError(
      response.status >= 500 ? 503 : 400,
      String(json?.code || `DODO_${response.status}`),
      'License provider rejected the request.',
    );
  }
  return json;
}

async function safeDeactivate(licenseKey, instanceId) {
  if (!instanceId) return false;
  try {
    await dodoRequest(
      '/licenses/deactivate',
      {
        license_key: licenseKey,
        license_key_instance_id: instanceId,
      },
      200,
    );
    return true;
  } catch (_) {
    return false;
  }
}

async function activate({ licenseKey, installationId, licenseKeyHash, recordId }) {
  const expectedProductId = productId.value().trim();
  if (!expectedProductId) {
    throw new HttpError(503, 'PRODUCT_NOT_CONFIGURED', 'Product is not configured.');
  }

  const ref = db.collection(ACTIVATION_COLLECTION).doc(recordId);
  const state = await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    if (snap.exists) {
      const existing = snap.data();
      checkRecord(existing);
      if (existing.state === 'active' && existing.token) {
        return { kind: 'active', data: existing };
      }
      if (existing.state === 'pending' || existing.state === 'uncertain') {
        return { kind: existing.state, data: existing };
      }
      if (existing.state === 'wrong_product') {
        return { kind: 'wrong_product', data: existing };
      }
    }

    tx.set(
      ref,
      {
        state: 'pending',
        environment: liveMode(dodoEnvironment.value()) ? 'live' : 'test',
        product_id: expectedProductId,
        license_hash: licenseKeyHash,
        installation_id: installationId,
        created_at: FieldValue.serverTimestamp(),
        updated_at: FieldValue.serverTimestamp(),
      },
      { merge: true },
    );
    return { kind: 'new' };
  });

  if (state.kind === 'active') {
    // Recheck this exact installation without consuming a second activation.
    const verified = await validate({ licenseKey, recordId });
    if (!verified.valid) {
      throw new HttpError(403, 'LICENSE_INVALID', 'License is no longer active.');
    }
    return {
      token: verified.token,
      product_id: state.data.product_id,
      instance_id: state.data.instance_id,
      idempotent: true,
    };
  }
  if (state.kind === 'pending' || state.kind === 'uncertain') {
    throw new HttpError(
      409,
      'ACTIVATION_PENDING',
      'A previous activation attempt needs review before retrying.',
    );
  }
  if (state.kind === 'wrong_product') {
    throw new HttpError(
      403,
      'WRONG_PRODUCT',
      'This license belongs to another Nutrikuaa product.',
    );
  }

  let activation;
  try {
    activation = await dodoRequest(
      '/licenses/activate',
      {
        license_key: licenseKey,
        name: `Nutrikuaa-Nutri-${installationId}`,
      },
      201,
    );
  } catch (error) {
    if (error instanceof HttpError && error.status === 503) {
      await ref.set(
        {
          state: 'uncertain',
          updated_at: FieldValue.serverTimestamp(),
        },
        { merge: true },
      );
      throw new HttpError(
        503,
        'ACTIVATION_UNCERTAIN',
        'The provider response was uncertain. Automatic retry was blocked to protect activation slots.',
      );
    }

    await ref.delete().catch(() => {});
    throw error;
  }

  const actualProductId = String(activation?.product?.product_id || '');
  const instanceId = String(activation?.id || '');
  const licenseKeyId = String(activation?.license_key_id || '');

  if (!instanceId || !licenseKeyId || !actualProductId) {
    const released = await safeDeactivate(licenseKey, instanceId);
    await ref.set(
      {
        state: released ? 'invalid_response' : 'uncertain',
        updated_at: FieldValue.serverTimestamp(),
      },
      { merge: true },
    );
    throw new HttpError(
      502,
      'INVALID_PROVIDER_RESPONSE',
      'The license provider returned an incomplete activation.',
    );
  }

  if (actualProductId !== expectedProductId) {
    const released = await safeDeactivate(licenseKey, instanceId);
    await ref.set(
      {
        state: released ? 'wrong_product' : 'uncertain',
        actual_product_id: actualProductId,
        updated_at: FieldValue.serverTimestamp(),
      },
      { merge: true },
    );
    throw new HttpError(
      403,
      'WRONG_PRODUCT',
      released
        ? 'This license belongs to another Nutrikuaa product.'
        : 'Wrong product detected and the activation could not be safely released.',
    );
  }

  const payload = entitlementPayload({
    productId: expectedProductId,
    licenseKeyId,
    instanceId,
    installationId,
  });
  const token = signEntitlement(payload, signingPrivateKey.value());

  try {
    await ref.set(
      {
        state: 'active',
        product_id: expectedProductId,
        license_key_id: licenseKeyId,
        instance_id: instanceId,
        installation_id: installationId,
        token,
        activated_at: FieldValue.serverTimestamp(),
        updated_at: FieldValue.serverTimestamp(),
      },
      { merge: true },
    );
  } catch (error) {
    const released = await safeDeactivate(licenseKey, instanceId);
    logger.error('Failed to persist signed entitlement.', {
      activation_released: released,
    });
    throw new HttpError(
      503,
      released ? 'PERSISTENCE_FAILED' : 'ACTIVATION_UNCERTAIN',
      'Activation could not be persisted safely.',
    );
  }

  return {
    token,
    product_id: expectedProductId,
    instance_id: instanceId,
    idempotent: false,
  };
}

async function validate({ licenseKey, recordId }) {
  const ref = db.collection(ACTIVATION_COLLECTION).doc(recordId);
  const snap = await ref.get();
  if (!snap.exists || snap.data().state !== 'active') {
    throw new HttpError(404, 'ACTIVATION_NOT_FOUND', 'No active installation matches this key.');
  }

  const record = snap.data();
  checkRecord(record);
  const result = await dodoRequest(
    '/licenses/validate',
    {
      license_key: licenseKey,
      license_key_instance_id: record.instance_id,
    },
    200,
  );
  if (typeof result?.valid !== 'boolean') {
    throw new HttpError(503, 'VALIDATION_UNAVAILABLE', 'License validity could not be confirmed.');
  }
  const valid = result.valid;

  async function saveValidation(change) {
    await db.runTransaction(async (tx) => {
      const current = (await tx.get(ref)).data();
      if (current?.state !== 'active' || current.instance_id !== record.instance_id) {
        throw new HttpError(409, 'INSTALLATION_CHANGED', 'Installation changed during validation.');
      }
      checkRecord(current);
      tx.set(ref, change, { merge: true });
    });
  }

  if (!valid) {
    await saveValidation(
      {
        state: 'invalid',
        token: FieldValue.delete(),
        updated_at: FieldValue.serverTimestamp(),
      },
    );
    return { valid: false };
  }

  const payload = entitlementPayload({
    productId: record.product_id,
    licenseKeyId: record.license_key_id,
    instanceId: record.instance_id,
    installationId: record.installation_id,
  });
  const token = signEntitlement(payload, signingPrivateKey.value());
  await saveValidation({
    token,
    last_validated_at: FieldValue.serverTimestamp(),
    updated_at: FieldValue.serverTimestamp(),
  });

  return { valid: true, token };
}

async function deactivate({ licenseKey, recordId }) {
  const ref = db.collection(ACTIVATION_COLLECTION).doc(recordId);
  const snap = await ref.get();
  if (!snap.exists) {
    throw new HttpError(404, 'ACTIVATION_NOT_FOUND', 'No installation matches this key.');
  }
  checkRecord(snap.data());
  if (snap.data().state === 'deactivated') {
    return { deactivated: true, already_inactive: true };
  }
  if (snap.data().state !== 'active') {
    throw new HttpError(409, 'ACTIVATION_NOT_ACTIVE', 'The installation needs review before deactivation.');
  }

  const record = snap.data();
  await dodoRequest(
    '/licenses/deactivate',
    {
      license_key: licenseKey,
      license_key_instance_id: record.instance_id,
    },
    200,
  );

  await ref.set(
    {
      state: 'deactivated',
      token: FieldValue.delete(),
      deactivated_at: FieldValue.serverTimestamp(),
      updated_at: FieldValue.serverTimestamp(),
    },
    { merge: true },
  );
  return { deactivated: true, already_inactive: false };
}

exports.nutriLicense = onRequest(
  {
    region: 'us-central1',
    minInstances: 0,
    timeoutSeconds: 30,
    secrets: [signingPrivateKey, hashSecret],
  },
  async (req, res) => {
    res.set('Cache-Control', 'no-store');
    res.set('X-Content-Type-Options', 'nosniff');

    if (!setCors(req, res)) {
      res.status(403).json({ code: 'ORIGIN_NOT_ALLOWED', message: 'Origin is not allowed.' });
      return;
    }
    if (req.method === 'OPTIONS') {
      res.status(204).send('');
      return;
    }
    if (req.method !== 'POST') {
      res.status(405).json({ code: 'METHOD_NOT_ALLOWED', message: 'Use POST.' });
      return;
    }

    try {
      // Enforce the environment guard for all operations, including cached activations.
      if (liveMode(dodoEnvironment.value()) && !allowLive.value()) {
        throw new HttpError(503, 'LIVE_DISABLED', 'Live licensing is temporarily disabled.');
      }
      dodoBaseUrl(dodoEnvironment.value(), allowLive.value());
      if (!validTarget(dodoEnvironment.value(), allowLive.value(), productId.value().trim(),
        process.env.FUNCTIONS_EMULATOR === 'true' || Boolean(process.env.FIRESTORE_EMULATOR_HOST))) {
        throw new HttpError(503, 'INVALID_TARGET', 'License configuration unavailable.');
      }
      const input = normalizeRequest(req.body);
      const secret = hashSecret.value();
      const keyHash = licenseHash(secret, input.licenseKey);
      if (publicLicenses.value() === true) {
        if (!liveMode(dodoEnvironment.value()) || pilot.value() !== 'off') {
          throw new HttpError(503, 'ROLLOUT_CONFLICT', 'Check license deployment settings.');
        }
      } else if (liveMode(dodoEnvironment.value())) {
        const match = /^(\d{13})_([a-f0-9]{64})$/.exec(pilot.value() || '');
        if (!match || Number(match[1]) <= Date.now()) {
          throw new HttpError(503, 'PILOT_CLOSED', 'Pilot unavailable.');
        }
        if (match[2] !== keyHash) {
          throw new HttpError(403, 'PILOT_ONLY', 'Restricted pilot.');
        }
      }
      const recordId = activationRecordId(
        secret,
        input.licenseKey,
        input.installationId,
      );

      await enforceRateLimit(keyHash);

      let result;
      if (input.action === 'activate') {
        result = await activate({
          licenseKey: input.licenseKey,
          installationId: input.installationId,
          licenseKeyHash: keyHash,
          recordId,
        });
      } else if (input.action === 'validate') {
        result = await validate({
          licenseKey: input.licenseKey,
          recordId,
        });
      } else {
        result = await deactivate({
          licenseKey: input.licenseKey,
          recordId,
        });
      }

      res.status(200).json(result);
    } catch (error) {
      if (error instanceof HttpError) {
        res.status(error.status).json({ code: error.code, message: error.message });
        return;
      }

      logger.error('Unhandled license service error.', {
        name: error?.name,
      });
      res.status(500).json({
        code: 'INTERNAL_ERROR',
        message: 'License service failed safely.',
      });
    }
  },
);
