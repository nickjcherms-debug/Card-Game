// Card Game Academy offline service worker.
// Strategy: serve from cache first, update the cache in the background
// ("stale-while-revalidate"). After one online visit the app works offline.
const CACHE = 'cga-v1';
const CORE = ['./', 'index.html', 'flutter_bootstrap.js', 'main.dart.js', 'manifest.json',
              'icons/Icon-192.png', 'favicon.png'];

self.addEventListener('install', (event) => {
  event.waitUntil(caches.open(CACHE).then((c) => c.addAll(CORE).catch(() => {})).then(() => self.skipWaiting()));
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    caches.keys().then((keys) => Promise.all(keys.filter((k) => k !== CACHE).map((k) => caches.delete(k))))
      .then(() => self.clients.claim()));
});

self.addEventListener('fetch', (event) => {
  const req = event.request;
  if (req.method !== 'GET') return;
  const url = new URL(req.url);
  // Never cache AI tutor requests.
  if (url.hostname.endsWith('googleapis.com') && url.pathname.includes('generateContent')) return;
  event.respondWith(
    caches.open(CACHE).then(async (cache) => {
      const cached = await cache.match(req, { ignoreSearch: url.origin === self.location.origin });
      const network = fetch(req).then((res) => {
        if (res && (res.ok || res.type === 'opaque')) cache.put(req, res.clone());
        return res;
      }).catch(() => cached);
      return cached || network;
    })
  );
});
