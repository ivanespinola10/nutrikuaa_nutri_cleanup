'use strict';
// Web Locks prevents two tabs from using the private vault concurrently.
// The browser releases the lock automatically when this document is destroyed.
let held = false;
let acquiring = null;
window.nutriAcquireVaultLock = function () {
  if (held) return Promise.resolve(true);
  if (acquiring) return acquiring;
  if (!navigator.locks || !window.isSecureContext) return Promise.resolve(false);
  acquiring = new Promise(resolve => {
    navigator.locks.request('nutrikuaa-clinical-v1', { ifAvailable: true }, lock => {
      if (!lock) { acquiring = null; resolve(false); return; }
      held = true;
      resolve(true);
      return new Promise(() => {});
    }).catch(() => { acquiring = null; resolve(false); });
  });
  return acquiring;
};
