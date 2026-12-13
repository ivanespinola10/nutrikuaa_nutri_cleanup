'use strict';
const PREFIX = 'nutrikuaa-nutri-release-';
const CACHE = PREFIX + '__BUILD_ID__';
const HASHES = __ASSET_HASHES__;
const ROOT = new URL(self.registration.scope);
const ASSETS = new Map(Object.entries(HASHES).map(([path, hash]) => [new URL(path, ROOT).href, hash]));

async function installRelease() {
  const cache = await caches.open(CACHE);
  const entries = [...ASSETS.entries()];
  try {
    // Limit concurrent downloads; the bundled food catalog can be large.
    for (let i = 0; i < entries.length; i += 3) {
      await Promise.all(entries.slice(i, i + 3).map(async ([url, expected]) => {
        const response = await fetch(url, { cache: 'reload', credentials: 'same-origin' });
        if (!response.ok || response.redirected) throw new Error('Offline asset unavailable');
        const bytes = await response.clone().arrayBuffer();
        const hash = [...new Uint8Array(await crypto.subtle.digest('SHA-256', bytes))]
          .map(byte => byte.toString(16).padStart(2, '0')).join('');
        if (hash !== expected) throw new Error('Offline asset failed integrity verification');
        await cache.put(url, response);
      }));
    }
  } catch (error) {
    await caches.delete(CACHE);
    throw error;
  }
}
self.addEventListener('install', event => event.waitUntil(installRelease()));
// Do not skipWaiting: active tabs keep a consistent release until they close.
self.addEventListener('activate', event => event.waitUntil((async () => {
  for (const name of await caches.keys()) {
    if (name.startsWith(PREFIX) && name !== CACHE) await caches.delete(name);
  }
  await self.clients.claim();
})()));
self.addEventListener('fetch', event => {
  const request = event.request;
  if (request.method !== 'GET') return;
  const url = new URL(request.url);
  if (url.origin !== ROOT.origin) return;
  url.search = '';
  url.hash = '';
  let key = url.href;
  if (request.mode === 'navigate' && key === ROOT.href) key = new URL('index.html', ROOT).href;
  if (!ASSETS.has(key)) return;
  // No runtime caching: licensing, user data, and arbitrary URLs stay outside this cache.
  event.respondWith((async () => {
    const cache = await caches.open(CACHE);
    const response = await cache.match(key);
    return response || fetch(request);
  })());
});
