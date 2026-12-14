// Service worker de GMAO Plaisance : rien n'est mis en cache pour travailler
// hors ligne (hors périmètre V1). Il garde seulement une page « Hors
// connexion » claire, montrée quand une page ne peut pas être chargée.
const CACHE = "gmao-offline-v1"
const OFFLINE_PAGE = "/offline.html"

self.addEventListener("install", (event) => {
  event.waitUntil(caches.open(CACHE).then((cache) => cache.add(new Request(OFFLINE_PAGE, { cache: "reload" }))))
  self.skipWaiting()
})

self.addEventListener("activate", (event) => {
  event.waitUntil(
    caches.keys()
      .then((keys) => Promise.all(keys.filter((key) => key !== CACHE).map((key) => caches.delete(key))))
      .then(() => self.clients.claim())
  )
})

self.addEventListener("fetch", (event) => {
  if (event.request.mode !== "navigate") return

  event.respondWith(
    fetch(event.request).catch(() => caches.match(OFFLINE_PAGE, { cacheName: CACHE }))
  )
})
