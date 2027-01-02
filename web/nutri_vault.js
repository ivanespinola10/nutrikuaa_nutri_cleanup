'use strict';
// Web Locks prevents two tabs from using the private vault concurrently.
// The browser releases the lock automatically when this document is destroyed.
let held = false;
let anotherTab = false;
window.nutriVaultInUse = () => anotherTab;
let acquiring = null;
window.nutriAcquireVaultLock = function () {
  if (held) return Promise.resolve(true);
  if (acquiring) return acquiring;
  anotherTab = false;
  if (!navigator.locks || !window.isSecureContext) return Promise.resolve(false);
  acquiring = new Promise(resolve => {
    navigator.locks.request('nutrikuaa-clinical-v1', { ifAvailable: true }, lock => {
      if (!lock) { anotherTab = true; acquiring = null; resolve(false); return; }
      held = true;
      resolve(true);
      return new Promise(() => {});
    }).catch(() => { acquiring = null; resolve(false); });
  });
  return acquiring;
};


// Arm only after successful vault authentication. Reload destroys the page,
// including dialogs, decrypted views and the dedicated SQLite worker.
window.nutriStartIdleLock = function () {
  if (!held) throw new Error('Local vault lock required');
  const limit = 15 * 60 * 1000;
  const warning = 60 * 1000;
  let last = Date.now(), tick = performance.now(), closed = false;
  let banner;
  function check(event) {
    if (closed) return;
    const now = Date.now(), mono = performance.now();
    const elapsed = Math.max(now - last, mono - tick);
    if (elapsed >= limit || now < last || event?.persisted === true) {
      closed = true;
      event?.stopImmediatePropagation();
      if (event?.cancelable) event.preventDefault();
      document.body.replaceChildren('Espacio bloqueado por inactividad. Volvé a abrir Nutri para ingresar.');
      window.location.reload();
      return;
    }
    if (event?.isTrusted && ['pointerdown','keydown','wheel','touchstart','input'].includes(event.type)
        && !document.hidden) {
      last = now;
      tick = mono;
      banner?.remove();
      banner = null;
    } else if (elapsed >= limit - warning && !banner && !document.hidden) {
      banner = document.createElement('button');
      banner.type = 'button';
      banner.setAttribute('aria-live', 'assertive');
      banner.textContent = 'Bloqueo en menos de un minuto. Tocá para continuar y guardá tus cambios.';
      Object.assign(banner.style, {position:'fixed', top:'10px', left:'5%', width:'90%',
        padding:'14px', color:'white', background:'#125c4e', borderRadius:'12px',
        fontSize:'16px', zIndex:'2147483647'});
      document.body.append(banner);
    }
  }
  for (const type of ['pointerdown','keydown','touchstart','wheel','input','focus','pageshow','visibilitychange']) {
    window.addEventListener(type, check, true);
  }
  setInterval(check, 1000);
};
