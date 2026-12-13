/* Only public application assets are cached. Never cache clinical data or API calls. */
(() => {
  'use strict';
  const state = { offlineReady: false, persisted: null, error: null };
  window.nutriPwaStatus = state;
  if (navigator.storage && navigator.storage.persisted) {
    navigator.storage.persisted().then(value => { state.persisted = value; }).catch(() => {});
    // A user gesture gives browsers the opportunity to grant persistence.
    window.addEventListener('pointerdown', () => {
      if (navigator.storage.persist) {
        navigator.storage.persist().then(value => { state.persisted = value; }).catch(() => {});
      }
    }, { once: true });
  }
  if (!('serviceWorker' in navigator) || !window.isSecureContext) return;
  const scope = new URL('./', document.baseURI);
  navigator.serviceWorker.register(new URL('nutri_offline_worker.js', scope), { scope: scope.href })
    .then(async registration => {
      const update = () => {
        const worker = navigator.serviceWorker.controller;
        state.offlineReady = !!worker && worker.scriptURL === new URL('nutri_offline_worker.js', scope).href;
      };
      navigator.serviceWorker.addEventListener('controllerchange', update);
      await navigator.serviceWorker.ready;
      update();
    })
    .catch(() => { state.error = 'No se pudo preparar el uso sin conexión.'; });
})();
