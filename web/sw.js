// Nur für die lokale Web-App (/lokal/): erst das Netz, ohne Netz der zuletzt geladene Stand.
const CACHE = 'pd-lokal-v1';
self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', (e) => e.waitUntil(self.clients.claim()));
self.addEventListener('fetch', (e) => {
  const url = new URL(e.request.url);
  const eigene = url.origin === location.origin && url.pathname.startsWith('/lokal/');
  const schrift = url.hostname === 'fonts.gstatic.com';
  if (e.request.method !== 'GET' || !(eigene || schrift)) return;
  e.respondWith(
    fetch(e.request)
      .then((r) => {
        if (r.ok) {
          const kopie = r.clone();
          caches.open(CACHE).then((c) => c.put(e.request, kopie));
        }
        return r;
      })
      .catch(() => caches.match(e.request, { ignoreSearch: true })),
  );
});
