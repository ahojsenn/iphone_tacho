// Tacho: Service Worker für Kartenkacheln und die Seite selbst.
// - Kacheln: dauerhaft im Gerät gespeichert, zuerst aus dem Speicher (schnell, spart Daten, geht
//   ohne Netz). Ältere als 30 Tage werden gezeigt und im Hintergrund erneuert.
// - Seite, Bilder und MapLibre: zuerst aus dem Netz (immer aktuell), ohne Netz aus dem Speicher.
// - Alles andere (Routing, Adresssuche) läuft unverändert durch.

const TILES = "tacho-tiles-v1";
const APP = "tacho-app-v1";
const MAX_TILES = 6000;                    // etwa 100–150 MB
const MAX_AGE = 30 * 24 * 3600 * 1000;     // danach im Hintergrund erneuern
const TILE_HOSTS = /(^|\.)(tile\.openstreetmap\.org|tile\.openstreetmap\.de|tile-cyclosm\.openstreetmap\.fr|tile\.opentopomap\.org)$/;
const APP_HOSTS = /^cdn\.jsdelivr\.net$/;

self.addEventListener("install", () => self.skipWaiting());
self.addEventListener("activate", (e) => e.waitUntil((async () => {
  for (const k of await caches.keys()) if (k.startsWith("tacho-") && k !== TILES && k !== APP) await caches.delete(k);
  await self.clients.claim();
})()));

self.addEventListener("fetch", (e) => {
  const req = e.request;
  if (req.method !== "GET") return;
  const url = new URL(req.url);
  if (TILE_HOSTS.test(url.hostname)) e.respondWith(tile(req, e));
  else if ((url.origin === location.origin && !url.pathname.endsWith("sw.js")) || APP_HOSTS.test(url.hostname)) {
    e.respondWith(networkFirst(req));
  }
});

// --- Kacheln ---------------------------------------------------------------

async function tile(req, e) {
  const cache = await caches.open(TILES);
  const key = req.url;
  const hit = await cache.match(key);
  if (hit) {
    const at = Number(hit.headers.get("x-tacho-cached") || 0);
    if (Date.now() - at > MAX_AGE) e.waitUntil(fetchTile(cache, key).catch(() => {}));
    return hit;
  }
  try {
    return await fetchTile(cache, key);
  } catch (err) {
    return new Response("", { status: 504, statusText: "offline" });
  }
}

/** Kachel laden und mit Zeitstempel speichern. */
async function fetchTile(cache, key) {
  const res = await fetch(key, { mode: "cors", credentials: "omit" });
  if (!res.ok) return res;
  const body = await res.blob();
  const headers = new Headers(res.headers);
  headers.set("x-tacho-cached", String(Date.now()));
  await cache.put(key, new Response(body, { status: 200, headers }));
  trimSoon();
  return new Response(body, { status: 200, headers });
}

// Älteste Kacheln löschen, wenn es zu viele werden (gesammelt, nicht nach jeder Kachel).
let trimTimer = null;
function trimSoon() {
  if (trimTimer) return;
  trimTimer = setTimeout(async () => {
    trimTimer = null;
    const cache = await caches.open(TILES);
    const keys = await cache.keys();
    const extra = keys.length - MAX_TILES;
    for (let i = 0; i < extra + 300 && extra > 0; i++) await cache.delete(keys[i]);
  }, 5000);
}

// --- Seite -----------------------------------------------------------------

async function networkFirst(req) {
  const cache = await caches.open(APP);
  // Ohne Parameter speichern (geteilte Tour-Links sind dieselbe Seite).
  const u = new URL(req.url), key = u.origin + u.pathname;
  try {
    const res = await fetch(req);
    if (res.ok && (res.type === "basic" || res.type === "cors")) cache.put(key, res.clone());
    return res;
  } catch (err) {
    const hit = await cache.match(key);
    if (hit) return hit;
    throw err;
  }
}
