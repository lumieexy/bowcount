// Offline support: keeps BowCount working with no signal at the gym.
const V = 'eightcount-v30';
const CORE = ['./', './index.html', './brand/editor-preview.png', './config.js', './manifest.webmanifest', './icon.svg', './icon-192.png', './icon-512.png', './apple-touch-icon.png', './stickers/bow.svg', './stickers/sparkles.svg', './stickers/butterfly.svg', './stickers/bunny.svg', './stickers/pearl-heart.svg', './stickers/chrome-heart.svg', './stickers/rainbow-cloud.svg', './stickers/daisy.svg',
  'https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2.45.4/dist/umd/supabase.js'];
self.addEventListener('install', e => {
  e.waitUntil(caches.open(V).then(c => Promise.all(CORE.map(u => c.add(u).catch(() => {})))).then(() => self.skipWaiting()));
});
self.addEventListener('activate', e => {
  e.waitUntil(caches.keys().then(ks => Promise.all(ks.filter(k => k !== V).map(k => caches.delete(k)))).then(() => self.clients.claim()));
});
self.addEventListener('fetch', e => {
  const r = e.request;
  if (r.method !== 'GET') return;
  const u = new URL(r.url);
  const mine = u.origin === location.origin;
  const lib = u.hostname === 'cdn.jsdelivr.net' || u.hostname === 'fonts.googleapis.com' || u.hostname === 'fonts.gstatic.com';
  if (!mine && !lib) return; // never cache Supabase data or music
  if (mine && (r.mode === 'navigate' || u.pathname.endsWith('/config.js') || u.pathname.endsWith('/index.html'))) {
    // Fresh copy when online, saved copy when offline.
    e.respondWith(fetch(r).then(res => { const c = res.clone(); caches.open(V).then(x => x.put(r, c)); return res; })
      .catch(() => caches.match(r).then(m => m || caches.match('./index.html'))));
    return;
  }
  e.respondWith(caches.match(r).then(m => m || fetch(r).then(res => {
    if (res.ok || res.type === 'opaque') { const c = res.clone(); caches.open(V).then(x => x.put(r, c)); }
    return res;
  })));
});
