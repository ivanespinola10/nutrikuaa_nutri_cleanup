/* Only public application assets are cached. Never cache clinical data or API calls. */
(() => {
  'use strict';
  const state = { offlineReady: false, persisted: null, persistenceChecks: 0, error: null };
  window.nutriPwaStatus = state;
  // Only the explicit vault button may request persistent storage.
  window.nutriStoragePersistence = async request => {
    try {
      const storage = navigator.storage;
      const value = request ? await storage.persist() : await storage.persisted();
      state.persisted = typeof value === 'boolean' ? value : null;
    } catch (_) {
      state.persisted = null;
    }
    state.persistenceChecks++;
    return state.persisted;
  };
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
