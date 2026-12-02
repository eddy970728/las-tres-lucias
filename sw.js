// Service worker de Las Tres Lucías (LunaDoggyBru Studios)
// Páginas: primero internet, si falla usa la copia guardada. Tipografías, íconos y librerías: copia guardada.
// Nunca guarda datos de Supabase (pedidos, menú): siempre se piden en vivo.
const V = 'tl-v5';
const BASE = ['./', 'index.html', 'panel.html', 'privacidad.html', 'fonts/fonts.css', 'icons/carta-192.png', 'icons/panel-192.png', 'img/fachada.webp'];
self.addEventListener('install', e => { e.waitUntil(caches.open(V).then(c => c.addAll(BASE)).then(() => self.skipWaiting())); });
self.addEventListener('activate', e => { e.waitUntil(caches.keys().then(ks => Promise.all(ks.filter(k => k !== V).map(k => caches.delete(k)))).then(() => self.clients.claim())); });
self.addEventListener('fetch', e => {
  const r = e.request, u = new URL(r.url);
  if (r.method !== 'GET' || u.hostname.endsWith('supabase.co')) return;
  if (r.mode === 'navigate' || r.destination === 'document'){
    e.respondWith(fetch(r).then(res => { const cp = res.clone(); caches.open(V).then(c => c.put(r, cp)); return res; })
      .catch(() => caches.match(r, { ignoreSearch: true }).then(m => m || caches.match('index.html'))));
    return;
  }
  const estatico = u.origin === location.origin ? /\.(woff2|css|png|ico|json)$/.test(u.pathname) : u.hostname === 'cdn.jsdelivr.net';
  if (estatico){
    e.respondWith(caches.match(r).then(m => m || fetch(r).then(res => { if (res.ok){ const cp = res.clone(); caches.open(V).then(c => c.put(r, cp)); } return res; })));
  }
});
