// RelayTrack — backend locale Ship24 (Node.js, solo moduli integrati).
// La chiave Ship24 viene letta esclusivamente da backend/server/.env (SHIP24_API_KEY).
// Non viene mai stampata nei log.
import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const SHIP24_BASE_URL = 'https://api.ship24.com/public/v1';

// ---------- .env ----------
function loadEnvFile(file) {
  if (!fs.existsSync(file)) return;
  const text = fs.readFileSync(file, 'utf8');
  for (const rawLine of text.split(/\r?\n/)) {
    const line = rawLine.trim();
    if (!line || line.startsWith('#')) continue;
    const eq = line.indexOf('=');
    if (eq < 0) continue;
    const key = line.slice(0, eq).trim();
    let value = line.slice(eq + 1).trim();
    if ((value.startsWith('"') && value.endsWith('"')) || (value.startsWith("'") && value.endsWith("'"))) {
      value = value.slice(1, -1);
    }
    if (!(key in process.env)) process.env[key] = value;
  }
}
loadEnvFile(path.join(__dirname, '.env'));

const PORT = Number(process.env.PORT || 8787);
const HOST = process.env.HOST || '0.0.0.0';
const GEOCODING_ENABLED = process.env.GEOCODING_ENABLED !== 'false';
const GEOCODE_CACHE_FILE = path.join(__dirname, '.geocode-cache.json');

const ship24Key = () => (process.env.SHIP24_API_KEY || '').trim();

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

// ---------- HTTP helpers ----------
const CORS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'GET,POST,OPTIONS',
  'Access-Control-Allow-Headers': 'Content-Type, Accept',
};

function send(res, status, body) {
  res.writeHead(status, { ...CORS, 'Content-Type': 'application/json; charset=utf-8' });
  res.end(JSON.stringify(body));
}

function readJson(req) {
  return new Promise((resolve, reject) => {
    let data = '';
    req.on('data', (chunk) => {
      data += chunk;
      if (data.length > 1_000_000) reject(new Error('payload_too_large'));
    });
    req.on('end', () => {
      if (!data) return resolve({});
      try {
        resolve(JSON.parse(data));
      } catch {
        reject(new Error('invalid_json'));
      }
    });
    req.on('error', reject);
  });
}

// ---------- Ship24 client ----------
class Ship24Error extends Error {
  constructor(status, code, message, retryAfterSeconds) {
    super(message);
    this.status = status;
    this.code = code;
    this.retryAfterSeconds = retryAfterSeconds;
  }
}

async function parseShip24Error(res) {
  let code = `http_${res.status}`;
  let message = res.statusText || 'Errore Ship24';
  try {
    const text = await res.text();
    try {
      const body = JSON.parse(text);
      const first = body?.errors?.[0];
      if (first?.code) code = first.code;
      if (first?.message) message = first.message;
      else if (body?.message) message = body.message;
    } catch {
      if (text) message = text.slice(0, 300);
    }
  } catch {}
  if (res.status === 401 && code.startsWith('http_')) code = 'auth_invalid_api_key';
  if (res.status === 403 && code.startsWith('http_')) code = 'quota_limit_reached';
  if (res.status === 429) code = 'rate_limited';
  const ra = Number(res.headers.get('retry-after') ?? res.headers.get('ratelimit-reset') ?? '');
  return new Ship24Error(res.status, code, message, Number.isFinite(ra) && ra > 0 ? ra : undefined);
}

async function ship24(pathname, init = {}, timeoutMs = 70000) {
  const key = ship24Key();
  if (!key) throw new Ship24Error(503, 'ship24_key_missing', 'SHIP24_API_KEY non configurata in backend/server/.env');
  let lastError;
  for (let attempt = 1; attempt <= 3; attempt++) {
    let res;
    try {
      res = await fetch(`${SHIP24_BASE_URL}${pathname}`, {
        ...init,
        signal: AbortSignal.timeout(timeoutMs),
        headers: {
          Authorization: `Bearer ${key}`,
          'Content-Type': 'application/json; charset=utf-8',
          Accept: 'application/json',
          ...(init.headers || {}),
        },
      });
    } catch (err) {
      const timeout = err && (err.name === 'TimeoutError' || err.name === 'AbortError');
      lastError = new Ship24Error(504, timeout ? 'ship24_timeout' : 'ship24_network_error', timeout ? 'Ship24 non ha risposto in tempo' : 'Errore di rete verso Ship24');
      if (attempt < 3) {
        await sleep(500 * 2 ** (attempt - 1));
        continue;
      }
      throw lastError;
    }
    if (res.ok) {
      const remaining = Number(res.headers.get('ratelimit-remaining') ?? '1');
      const reset = Number(res.headers.get('ratelimit-reset') ?? '1');
      if (remaining === 0 && Number.isFinite(reset) && reset > 0) await sleep(Math.min(reset, 2) * 1000);
      return res.json();
    }
    const error = await parseShip24Error(res);
    lastError = error;
    if ((res.status === 429 || res.status >= 500 || res.status === 409) && attempt < 3) {
      await sleep(error.retryAfterSeconds ? Math.min(error.retryAfterSeconds, 5) * 1000 : 700 * 2 ** (attempt - 1));
      continue;
    }
    throw error;
  }
  throw lastError;
}

// ---------- Mapping ----------
function mapMilestone(m) {
  switch (String(m || '').toLowerCase()) {
    case 'delivered':
      return 'delivered';
    case 'out_for_delivery':
    case 'available_for_pickup':
    case 'failed_attempt':
      return 'on_delivery';
    case 'exception':
      return 'exception';
    default:
      return 'pending';
  }
}

function toIso(v) {
  if (!v) return null;
  const d = new Date(v.length === 10 ? `${v}T00:00:00Z` : v);
  return Number.isNaN(d.getTime()) ? null : d.toISOString();
}

function sortEventsDesc(events) {
  return [...events].sort((a, b) => {
    const ta = toIso(a.occurrenceDatetime);
    const tb = toIso(b.occurrenceDatetime);
    const diff = (tb ? Date.parse(tb) : 0) - (ta ? Date.parse(ta) : 0);
    if (diff !== 0) return diff;
    return (b.order ?? 0) - (a.order ?? 0);
  });
}

// ---------- Couriers (cache 12h) ----------
let couriersCache = null;
async function getCouriers() {
  if (couriersCache && Date.now() - couriersCache.at < 12 * 3600 * 1000) return couriersCache.list;
  const body = await ship24('/couriers', { method: 'GET' }, 30000);
  const list = body?.data?.couriers ?? [];
  couriersCache = { at: Date.now(), list };
  return list;
}

async function courierName(code) {
  if (!code) return null;
  try {
    const list = await getCouriers();
    return list.find((c) => c.courierCode === code)?.courierName ?? code;
  } catch {
    return code;
  }
}

// ---------- Geocoding (solo località reali restituite da Ship24) ----------
const geocodeCache = new Map();
try {
  if (fs.existsSync(GEOCODE_CACHE_FILE)) {
    const saved = JSON.parse(fs.readFileSync(GEOCODE_CACHE_FILE, 'utf8'));
    for (const [k, v] of Object.entries(saved)) geocodeCache.set(k, v);
  }
} catch {}

function saveGeocodeCache() {
  try {
    fs.writeFileSync(GEOCODE_CACHE_FILE, JSON.stringify(Object.fromEntries(geocodeCache)));
  } catch {}
}

let lastNominatimAt = 0;
async function geocode(location) {
  const q = String(location || '').trim();
  if (!GEOCODING_ENABLED || q.length < 2) return null;
  if (geocodeCache.has(q)) return geocodeCache.get(q);
  try {
    const wait = 1100 - (Date.now() - lastNominatimAt);
    if (wait > 0) await sleep(wait);
    lastNominatimAt = Date.now();
    const url = new URL('https://nominatim.openstreetmap.org/search');
    url.searchParams.set('q', q);
    url.searchParams.set('format', 'jsonv2');
    url.searchParams.set('limit', '1');
    const res = await fetch(url, {
      signal: AbortSignal.timeout(8000),
      headers: { 'User-Agent': 'RelayTrack-local/1.0 (personal shipment tracker)', Accept: 'application/json' },
    });
    if (!res.ok) return null; // errore temporaneo: non memorizzare
    const rows = await res.json();
    const lat = rows?.[0]?.lat != null ? Number(rows[0].lat) : NaN;
    const lon = rows?.[0]?.lon != null ? Number(rows[0].lon) : NaN;
    const result = Number.isFinite(lat) && Number.isFinite(lon) ? { latitude: lat, longitude: lon } : null;
    geocodeCache.set(q, result);
    saveGeocodeCache();
    return result;
  } catch {
    return null;
  }
}

// ---------- Normalizzazione tracking ----------
async function normalizeTracking(tracking, { geocodeLimit = 10 } = {}) {
  const events = sortEventsDesc(tracking?.events ?? []);
  const milestone = tracking?.shipment?.statusMilestone ?? events[0]?.statusMilestone ?? null;
  const courierCode =
    events.find((e) => e.courierCode)?.courierCode ?? tracking?.tracker?.courierCode?.[0] ?? null;
  const out = [];
  let geocoded = 0;
  for (const e of events) {
    let coords = null;
    if (e.location) {
      const cached = geocodeCache.has(String(e.location).trim());
      if (cached || geocoded < geocodeLimit) {
        coords = await geocode(e.location);
        if (!cached) geocoded++;
      }
    }
    out.push({
      ship24_event_id: e.eventId ?? null,
      status_milestone: e.statusMilestone ?? null,
      status_description: e.status ?? null,
      location: e.location ?? null,
      occurred_at: toIso(e.occurrenceDatetime),
      courier_code: e.courierCode ?? null,
      latitude: coords?.latitude ?? null,
      longitude: coords?.longitude ?? null,
    });
  }
  const latest = events[0];
  return {
    trackerId: tracking?.tracker?.trackerId ?? null,
    trackingNumber: tracking?.tracker?.trackingNumber ?? null,
    courierCode,
    courierName: await courierName(courierCode),
    statusMilestone: milestone,
    statusCategory: mapMilestone(milestone),
    originLocation: tracking?.shipment?.originCountryCode ?? null,
    destinationLocation: tracking?.shipment?.destinationCountryCode ?? null,
    latestLocation: latest?.location ?? null,
    lastEventAt: toIso(latest?.occurrenceDatetime),
    estimatedDeliveryDate: tracking?.shipment?.delivery?.estimatedDeliveryDate ?? null,
    events: out,
    syncedAt: new Date().toISOString(),
  };
}

function ship24ErrorPayload(err) {
  if (err instanceof Ship24Error) {
    const status = err.status === 401 ? 502 : err.status >= 400 && err.status < 600 ? err.status : 502;
    return { status, body: { error: err.code, message: err.message, retryAfterSeconds: err.retryAfterSeconds ?? null } };
  }
  return { status: 500, body: { error: 'internal_error', message: err instanceof Error ? err.message : 'Errore interno' } };
}

const TRACKING_RE = /^[A-Za-z0-9][A-Za-z0-9-]{2,62}[A-Za-z0-9]$/;

// ---------- Server ----------
const server = http.createServer(async (req, res) => {
  const url = new URL(req.url || '/', `http://${req.headers.host || 'localhost'}`);
  const started = Date.now();
  res.on('finish', () => {
    console.log(`${new Date().toISOString()} ${req.method} ${url.pathname} -> ${res.statusCode} (${Date.now() - started} ms)`);
  });

  if (req.method === 'OPTIONS') {
    res.writeHead(204, CORS);
    return res.end();
  }

  try {
    if (req.method === 'GET' && url.pathname === '/health') {
      return send(res, 200, { ok: true, ship24Configured: Boolean(ship24Key()), geocoding: GEOCODING_ENABLED });
    }

    if (req.method === 'GET' && url.pathname === '/api/couriers') {
      const list = await getCouriers();
      return send(res, 200, { couriers: list.filter((c) => !c.isDeprecated) });
    }

    if (req.method === 'POST' && url.pathname === '/api/track') {
      let body;
      try {
        body = await readJson(req);
      } catch {
        return send(res, 400, { error: 'invalid_json', message: 'Corpo JSON non valido' });
      }
      const trackingNumber = String(body.trackingNumber ?? '').trim().replace(/\s+/g, '');
      if (!TRACKING_RE.test(trackingNumber)) {
        return send(res, 400, { error: 'invalid_tracking_number', message: 'Codice di tracking non valido' });
      }
      const payload = { trackingNumber };
      if (typeof body.courierCode === 'string' && body.courierCode.trim()) payload.courierCode = [body.courierCode.trim()];
      if (typeof body.destinationCountryCode === 'string' && body.destinationCountryCode.trim()) payload.destinationCountryCode = body.destinationCountryCode.trim().toUpperCase();
      if (typeof body.destinationPostCode === 'string' && body.destinationPostCode.trim()) payload.destinationPostCode = body.destinationPostCode.trim();
      if (typeof body.originCountryCode === 'string' && body.originCountryCode.trim()) payload.originCountryCode = body.originCountryCode.trim().toUpperCase();
      const result = await ship24('/trackers/track', { method: 'POST', body: JSON.stringify(payload) });
      const tracking = result?.data?.trackings?.[0];
      if (!tracking) {
        return send(res, 200, {
          trackingNumber,
          trackerId: null,
          courierCode: null,
          courierName: null,
          statusMilestone: 'pending',
          statusCategory: 'pending',
          originLocation: null,
          destinationLocation: null,
          latestLocation: null,
          lastEventAt: null,
          events: [],
          syncedAt: new Date().toISOString(),
        });
      }
      return send(res, 200, await normalizeTracking(tracking));
    }

    const m = url.pathname.match(/^\/api\/track\/([^/]+)$/);
    if (req.method === 'GET' && m) {
      const trackerId = decodeURIComponent(m[1]);
      if (!/^[A-Za-z0-9-]{1,100}$/.test(trackerId)) return send(res, 400, { error: 'invalid_tracker_id' });
      const result = await ship24(`/trackers/${encodeURIComponent(trackerId)}/results`, { method: 'GET' }, 30000);
      const tracking = result?.data?.trackings?.[0];
      if (!tracking) return send(res, 404, { error: 'tracker_not_found', message: 'Tracker non trovato' });
      return send(res, 200, await normalizeTracking(tracking));
    }

    return send(res, 404, { error: 'not_found' });
  } catch (err) {
    const { status, body } = ship24ErrorPayload(err);
    return send(res, status, body);
  }
});

server.listen(PORT, HOST, () => {
  console.log(`RelayTrack backend locale in ascolto su http://${HOST}:${PORT}`);
  console.log(`Ship24 configurato: ${ship24Key() ? 'sì' : 'no (manca SHIP24_API_KEY in backend/server/.env)'}`);
});
