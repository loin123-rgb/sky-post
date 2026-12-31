const CACHE_NAME = 'sky-post-dx-v6';
const CORE_ASSETS = [
  './',
  './index.html',
  './manifest.json',
  './assets/icon-app.svg',
  './assets/world_map_bg.jpg',
  './assets/bg_morning_sky.jpg',
  './assets/intro_endframe.jpg',
  './assets/intro_keyframe_16x9.jpg',
  './assets/ending_normal_startframe.jpg',
  './assets/ending_true_startframe.jpg',
  './assets/sprites/hero_fox.png',
  './assets/sprites/hero_hunter.png',
  './assets/sprites/hero_ruby.png',
  './assets/sprites/hero_postmaster.png',
  './assets/sprites/boss_slime.png',
  './assets/sprites/boss_bee.png',
  './assets/sprites/boss_wolf.png',
  './assets/sprites/boss_golem.png',
  './assets/sprites/pd_angelWings.png',
  './assets/sprites/pd_auroraWings.png',
  './assets/sprites/pd_royalCape.png',
  './assets/sprites/pd_windmillPack.png',
  './assets/sprites/pd_slimeCrown.png',
  './assets/sprites/pd_beeCrown.png'
];

self.addEventListener('install', (event) => {
  event.waitUntil(
    caches.open(CACHE_NAME)
      .then((cache) => cache.addAll(CORE_ASSETS).catch(() => {}))
      .then(() => self.skipWaiting())
  );
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    caches.keys()
      .then((keys) => Promise.all(keys.filter((k) => k !== CACHE_NAME).map((k) => caches.delete(k))))
      .then(() => self.clients.claim())
  );
});

self.addEventListener('fetch', (event) => {
  const req = event.request;
  if (req.method !== 'GET') return;
  const url = new URL(req.url);
  if (url.origin !== self.location.origin) return;

  // Let browser stream Range video requests directly without SW interference
  if (req.headers.has('range') || url.pathname.endsWith('.mp4')) return;

  // Network-First for HTML & manifest so GitHub Pages updates apply immediately
  const isDoc = req.mode === 'navigate' || url.pathname.endsWith('.html') || url.pathname.endsWith('manifest.json');
  if (isDoc) {
    event.respondWith(
      fetch(req)
        .then((res) => {
          if (res && res.status === 200) {
            const copy = res.clone();
            caches.open(CACHE_NAME).then((c) => c.put(req, copy));
          }
          return res;
        })
        .catch(() => caches.match(req).then((hit) => hit || caches.match('./index.html')))
    );
    return;
  }

  // Cache-First with background refresh for sprites, audio & images
  event.respondWith(
    caches.match(req).then((cached) => {
      const netFetch = fetch(req).then((res) => {
        if (res && res.status === 200) {
          const copy = res.clone();
          caches.open(CACHE_NAME).then((c) => c.put(req, copy));
        }
        return res;
      }).catch(() => cached);
      return cached || netFetch;
    })
  );
});
