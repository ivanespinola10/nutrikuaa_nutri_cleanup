'use strict';
const { dodoBaseUrl } = require('./license_core');

const LIVE_PRODUCT_ID = 'pdt_0NuzyzqOzYLoq6nOs3HEt';

function liveMode(environment) {
  return dodoBaseUrl(environment, true) === 'https://live.dodopayments.com';
}

function acceptsOrigin(origin, configured, environment) {
  if (!origin) return true; // Non-browser clients still require a valid license.
  const local = /^https?:\/\/(localhost|127\.0\.0\.1)(:\d+)?$/i.test(origin);
  if (liveMode(environment)) {
    return configured.includes(origin) && [
      'https://nutri.nutrikuaa.com', 'https://nutrikuaa-nutri.web.app',
      'http://127.0.0.1:18766',
    ].includes(origin);
  }
  return local || configured.includes(origin);
}

function validTarget(environment, allowLive, product, emulator) {
  if (!/^pdt_[a-zA-Z0-9_-]+$/.test(product)) return false;
  if (!liveMode(environment)) return !allowLive;
  return allowLive === true && !emulator && product === LIVE_PRODUCT_ID;
}

function sameTarget(record, product, environment) {
  const scope = liveMode(environment) ? 'live' : 'test';
  // Only pre-release TEST rows predate the environment field.
  return record.product_id === product &&
    (record.environment === scope || (scope === 'test' && record.environment === undefined));
}
module.exports = { liveMode, acceptsOrigin, validTarget, sameTarget };
