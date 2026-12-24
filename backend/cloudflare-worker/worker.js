// RelayTrack — backend Ship24 su Cloudflare Workers.
// Porting 1:1 di backend/server/index.mjs (stesse rotte, header, risposte ed errori).
// La chiave Ship24 è SOLO un secret cifrato del Worker (SHIP24_API_KEY), mai nel codice.

const SHIP24_BASE_URL = 'https://api.ship24.com/public/v1';

const CORS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'GET,POST,PATCH,OPTIONS',
  'Access-Control-Allow-Headers': 'Content-Type, Accept',
};

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

function json(status, body) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...CORS, 'Content-Type': 'application/json; charset=utf-8' },
  });
}

const ship24Key = (env) => String(env.SHIP24_API_KEY || '').trim();
const geocodingEnabled = (env) => env.GEOCODING_ENABLED !== 'false';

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

async function ship24(env, pathname, init = {}, timeoutMs = 70000) {
  const key = ship24Key(env);
  if (!key) throw new Ship24Error(503, 'ship24_key_missing', 'SHIP24_API_KEY non configurata nel Worker');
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

// ---------- Couriers (cache 12h, per isolate) ----------
let couriersCache = null;
async function getCouriers(env) {
  if (couriersCache && Date.now() - couriersCache.at < 12 * 3600 * 1000) return couriersCache.list;
  const body = await ship24(env, '/couriers', { method: 'GET' }, 30000);
  const list = body?.data?.couriers ?? [];
  couriersCache = { at: Date.now(), list };
  return list;
}

// ---------- Campi richiesti dai corrieri (requiredFields, cache 6h per isolate) ----------
let courierRequiredFieldsCache = null; // { at, map: Map<courierCode.toLowerCase(), requiredFields[]> }
const REQUIRED_FIELDS_TTL_MS = 6 * 3600 * 1000;

async function getCourierRequiredFieldsMap(env) {
  if (courierRequiredFieldsCache && Date.now() - courierRequiredFieldsCache.at < REQUIRED_FIELDS_TTL_MS) {
    return courierRequiredFieldsCache.map;
  }
  const list = await getCouriers(env); // GET https://api.ship24.com/public/v1/couriers (sola lettura, nessuna quota spedizioni)
  const map = new Map();
  for (const c of list) {
    if (!c || !c.courierCode) continue;
    map.set(String(c.courierCode).toLowerCase(), Array.isArray(c.requiredFields) ? c.requiredFields.filter((f) => typeof f === 'string') : []);
  }
  courierRequiredFieldsCache = { at: Date.now(), map };
  return map;
}

async function computeMissingRequiredFields(env, courierCode, suppliedPostCode, suppliedCountryCode) {
  let detected = [];
  if (courierCode) {
    try {
      const map = await getCourierRequiredFieldsMap(env);
      detected = [...(map.get(String(courierCode).toLowerCase()) ?? [])];
    } catch {
      detected = [];
    }
  }
  const missing = detected.filter((f) => {
    if (f === 'destinationPostCode') return !suppliedPostCode;
    if (f === 'destinationCountryCode') return !suppliedCountryCode;
    return false; // es. courierAccount: non gestito come campo destinazione
  });
  return { detectedCourierRequiredFields: detected, missingRequiredFields: missing };
}

// ---------- Validazione CAP / Paese di destinazione ----------
const POSTCODE_RE = /^[A-Za-z0-9 \-._/]{1,32}$/;
const COUNTRY_RE = /^[A-Za-z]{2,3}$/;

// Ritorna { value } (value = null se assente/vuoto) oppure { error } se non valido.
function parsePostCode(v) {
  if (v == null) return { value: null };
  if (typeof v !== 'string') return { error: 'destinationPostCode deve essere una stringa' };
  const t = v.trim();
  if (!t) return { value: null };
  if (!POSTCODE_RE.test(t)) return { error: 'destinationPostCode non valido (1-32 caratteri: lettere, numeri, spazio, - . _ /)' };
  return { value: t };
}
function parseCountryCode(v) {
  if (v == null) return { value: null };
  if (typeof v !== 'string') return { error: 'destinationCountryCode deve essere una stringa' };
  const t = v.trim().toUpperCase();
  if (!t) return { value: null };
  if (!COUNTRY_RE.test(t)) return { error: 'destinationCountryCode non valido (ISO 3166-1 alpha-2 o alpha-3, es. IT, FR, DEU)' };
  return { value: t };
}

const cleanStr = (v) => (typeof v === 'string' && v.trim() ? v.trim() : null);

// Legge CAP/Paese già presenti nella risposta Ship24 (tracker o shipment.recipient), con fallback sui valori forniti.
function extractDestinationInfo(tracking, supplied = {}) {
  const t = tracking?.tracker ?? {};
  const sh = tracking?.shipment ?? {};
  const r = sh?.recipient ?? {};
  const postCode = cleanStr(t.destinationPostCode) ?? cleanStr(sh.destinationPostCode) ?? cleanStr(r.destinationPostCode) ?? cleanStr(r.postCode) ?? cleanStr(supplied.destinationPostCode) ?? null;
  const country = cleanStr(t.destinationCountryCode) ?? cleanStr(sh.destinationCountryCode) ?? cleanStr(r.destinationCountryCode) ?? cleanStr(r.countryCode) ?? cleanStr(supplied.destinationCountryCode) ?? null;
  return { destinationPostCode: postCode, destinationCountryCode: country ? country.toUpperCase() : null };
}

async function withRequiredFields(env, normalized, tracking, supplied = {}) {
  const dest = extractDestinationInfo(tracking, supplied);
  const rf = await computeMissingRequiredFields(env, normalized?.courierCode ?? null, dest.destinationPostCode, dest.destinationCountryCode);
  return { ...normalized, ...dest, ...rf };
}

// Recupera i risultati di un tracker esistente (GET, non crea nulla) e li normalizza.
async function fetchTrackerResults(env, trackerId, supplied = {}) {
  const result = await ship24(env, `/trackers/${encodeURIComponent(trackerId)}/results`, { method: 'GET' }, 30000);
  const tracking = result?.data?.trackings?.[0];
  if (!tracking) return null;
  return withRequiredFields(env, await normalizeTracking(env, tracking), tracking, supplied);
}

function firstCourierCode(value) {
  if (Array.isArray(value)) {
    for (const item of value) {
      const code = firstCourierCode(item);
      if (code) return code;
    }
    return null;
  }
  if (typeof value !== 'string') return null;
  const code = value.trim();
  if (!code) return null;
  const lower = code.toLowerCase();
  if (lower === 'auto' || lower === 'autodetect' || lower === 'auto-detect' || lower === 'automatic') return null;
  return code;
}

function courierCodeFromTrackingNumbers(tracking) {
  const numbers = tracking?.shipment?.trackingNumbers ?? tracking?.tracker?.trackingNumbers;
  if (!Array.isArray(numbers)) return firstCourierCode(numbers);
  for (const item of numbers) {
    const fromItem = firstCourierCode(item?.courierCode) ?? firstCourierCode(item);
    if (fromItem) return fromItem;
  }
  return null;
}

function detectCourierCode(tracking, events) {
  for (const event of events ?? []) {
    const fromEvent = firstCourierCode(event?.courierCode);
    if (fromEvent) return fromEvent;
  }
  return firstCourierCode(tracking?.tracker?.courierCode)
    ?? firstCourierCode(tracking?.tracker?.courierCodes)
    ?? firstCourierCode(tracking?.shipment?.courierCode)
    ?? firstCourierCode(tracking?.shipment?.courierCodes)
    ?? firstCourierCode(tracking?.statistics?.courierCode)
    ?? courierCodeFromTrackingNumbers(tracking)
    ?? null;
}

function requestedCourierCode(body) {
  if (!body || typeof body !== 'object') return null;
  return firstCourierCode(body.courierCode);
}

async function courierName(env, code) {
  if (!code) return null;
  try {
    const list = await getCouriers(env);
    const wanted = String(code).toLowerCase();
    return list.find((c) => String(c.courierCode || '').toLowerCase() === wanted)?.courierName ?? code;
  } catch {
    return code;
  }
}

// ---------- Geocoding (solo località reali restituite da Ship24) ----------
const geocodeCache = new Map();
let lastNominatimAt = 0;
async function geocode(env, location) {
  const q = String(location || '').trim();
  if (!geocodingEnabled(env) || q.length < 2) return null;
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
    return result;
  } catch {
    return null;
  }
}

// ---------- Normalizzazione tracking ----------
async function normalizeTracking(env, tracking, { geocodeLimit = 10 } = {}) {
  const events = sortEventsDesc(tracking?.events ?? []);
  const milestone = tracking?.shipment?.statusMilestone ?? events[0]?.statusMilestone ?? null;
  const courierCode = detectCourierCode(tracking, events);
  const out = [];
  let geocoded = 0;
  for (const e of events) {
    let coords = null;
    if (e.location) {
      const cached = geocodeCache.has(String(e.location).trim());
      if (cached || geocoded < geocodeLimit) {
        coords = await geocode(env, e.location);
        if (!cached) geocoded++;
      }
    }
    out.push({
      ship24_event_id: e.eventId ?? null,
      status_milestone: e.statusMilestone ?? null,
      status_description: e.status ?? null,
      location: e.location ?? null,
      occurred_at: toIso(e.occurrenceDatetime),
      courier_code: firstCourierCode(e.courierCode),
      latitude: coords?.latitude ?? null,
      longitude: coords?.longitude ?? null,
    });
  }
  const latest = events[0];
  return {
    trackerId: tracking?.tracker?.trackerId ?? null,
    trackingNumber: tracking?.tracker?.trackingNumber ?? null,
    courierCode,
    courierName: await courierName(env, courierCode),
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

async function readJson(request) {
  const data = await request.text();
  if (data.length > 1_000_000) throw new Error('payload_too_large');
  if (!data) return {};
  try {
    return JSON.parse(data);
  } catch {
    throw new Error('invalid_json');
  }
}

// ---------- Traduzione gratuita (Google gtx -> Microsoft Edge -> MyMemory -> testo originale) ----------
const translateCache = new Map(); // `${targetLang}::${text}` -> translated
const TRANSLATE_CACHE_MAX = 2000;

function cacheTranslation(key, value) {
  if (translateCache.size >= TRANSLATE_CACHE_MAX) {
    const first = translateCache.keys().next().value;
    if (first !== undefined) translateCache.delete(first);
  }
  translateCache.set(key, value);
}

async function translateGoogle(text, targetLang) {
  const url = new URL('https://translate.googleapis.com/translate_a/single');
  url.searchParams.set('client', 'gtx');
  url.searchParams.set('sl', 'auto');
  url.searchParams.set('tl', targetLang);
  url.searchParams.set('dt', 't');
  url.searchParams.set('q', text);
  const res = await fetch(url, { signal: AbortSignal.timeout(8000), headers: { Accept: 'application/json' } });
  if (!res.ok) return null;
  const data = await res.json();
  if (!Array.isArray(data?.[0])) return null;
  const out = data[0].map((seg) => (Array.isArray(seg) && typeof seg[0] === 'string' ? seg[0] : '')).join('');
  return out.trim() ? out : null;
}

async function translateMyMemory(text, targetLang) {
  const url = new URL('https://api.mymemory.translated.net/get');
  url.searchParams.set('q', text);
  url.searchParams.set('langpair', `autodetect|${targetLang}`);
  const res = await fetch(url, { signal: AbortSignal.timeout(8000), headers: { Accept: 'application/json' } });
  if (!res.ok) return null;
  const data = await res.json();
  const out = data?.responseData?.translatedText;
  if (typeof out !== 'string' || !out.trim()) return null;
  if (Number(data?.responseStatus ?? 200) !== 200) return null;
  if (/MYMEMORY WARNING|QUERY LENGTH LIMIT|INVALID/i.test(out)) return null;
  return out;
}

// Fallback gratuito: traduttore di Microsoft Edge (MyMemory risponde 403 alle richieste dai Worker Cloudflare).
async function translateEdge(text, targetLang) {
  const url = new URL('https://edge.microsoft.com/translate/translatetext');
  url.searchParams.set('from', '');
  url.searchParams.set('to', targetLang);
  url.searchParams.set('isEnterpriseClient', 'false');
  const res = await fetch(url, {
    method: 'POST',
    signal: AbortSignal.timeout(8000),
    headers: {
      'Content-Type': 'application/json',
      'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36 Edg/131.0.0.0',
    },
    body: JSON.stringify([text]),
  });
  if (!res.ok) return null;
  const data = await res.json();
  const out = data?.[0]?.translations?.[0]?.text;
  return typeof out === 'string' && out.trim() ? out : null;
}

async function translateOne(text, targetLang) {
  const trimmed = text.trim();
  if (!trimmed) return text;
  const key = `${targetLang}::${text}`;
  if (translateCache.has(key)) return translateCache.get(key);
  let out = null;
  try { out = await translateGoogle(trimmed, targetLang); } catch { out = null; }
  if (!out) {
    try { out = await translateEdge(trimmed, targetLang); } catch { out = null; }
  }
  if (!out) {
    try { out = await translateMyMemory(trimmed, targetLang); } catch { out = null; }
  }
  if (!out) return text; // entrambi falliti: originale, non memorizzare
  cacheTranslation(key, out);
  return out;
}

async function translateMany(texts, targetLang, concurrency = 5) {
  const results = new Array(texts.length);
  let next = 0;
  async function worker() {
    while (next < texts.length) {
      const i = next++;
      try {
        results[i] = await translateOne(texts[i], targetLang);
      } catch {
        results[i] = texts[i];
      }
    }
  }
  await Promise.all(Array.from({ length: Math.min(concurrency, texts.length) }, worker));
  return results;
}

// ---------- Router ----------
async function handle(request, env) {
  const url = new URL(request.url);

  if (request.method === 'OPTIONS') {
    return new Response(null, { status: 204, headers: CORS });
  }

  try {
    if (request.method === 'GET' && url.pathname === '/health') {
      return json(200, { ok: true, ship24Configured: Boolean(ship24Key(env)), geocoding: geocodingEnabled(env) });
    }

    if (request.method === 'GET' && url.pathname === '/api/couriers') {
      const list = await getCouriers(env);
      return json(200, { couriers: list.filter((c) => !c.isDeprecated) });
    }

    if (request.method === 'POST' && url.pathname === '/api/track') {
      let body;
      try {
        body = await readJson(request);
      } catch {
        return json(400, { error: 'invalid_json', message: 'Corpo JSON non valido' });
      }
      const trackingNumber = String(body.trackingNumber ?? '').trim().replace(/\s+/g, '');
      if (!TRACKING_RE.test(trackingNumber)) {
        return json(400, { error: 'invalid_tracking_number', message: 'Codice di tracking non valido' });
      }
      const payload = { trackingNumber };
      const courierCode = requestedCourierCode(body);
      if (courierCode) payload.courierCode = [courierCode];
      const pc = parsePostCode(body.destinationPostCode);
      if (pc.error) return json(400, { error: 'invalid_destination_post_code', message: pc.error });
      const cc = parseCountryCode(body.destinationCountryCode);
      if (cc.error) return json(400, { error: 'invalid_destination_country_code', message: cc.error });
      if (cc.value) payload.destinationCountryCode = cc.value;
      if (pc.value) payload.destinationPostCode = pc.value;
      if (typeof body.originCountryCode === 'string' && body.originCountryCode.trim()) payload.originCountryCode = body.originCountryCode.trim().toUpperCase();
      const supplied = { destinationPostCode: pc.value, destinationCountryCode: cc.value };
      const result = await ship24(env, '/trackers/track', { method: 'POST', body: JSON.stringify(payload) });
      const tracking = result?.data?.trackings?.[0];
      if (!tracking) {
        const requestedCourier = payload.courierCode?.[0] ?? null;
        const rf = await computeMissingRequiredFields(env, requestedCourier, pc.value, cc.value);
        return json(200, {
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
          destinationPostCode: pc.value,
          destinationCountryCode: cc.value,
          ...rf,
        });
      }
      return json(200, await withRequiredFields(env, await normalizeTracking(env, tracking), tracking, supplied));
    }

    const m = url.pathname.match(/^\/api\/track\/([^/]+)$/);
    if (request.method === 'GET' && m) {
      const trackerId = decodeURIComponent(m[1]);
      if (!/^[A-Za-z0-9-]{1,100}$/.test(trackerId)) return json(400, { error: 'invalid_tracker_id' });
      const hintPc = parsePostCode(url.searchParams.get('destinationPostCode'));
      const hintCc = parseCountryCode(url.searchParams.get('destinationCountryCode'));
      const supplied = {
        destinationPostCode: hintPc.error ? null : hintPc.value,
        destinationCountryCode: hintCc.error ? null : hintCc.value,
      };
      const out = await fetchTrackerResults(env, trackerId, supplied);
      if (!out) return json(404, { error: 'tracker_not_found', message: 'Tracker non trovato' });
      return json(200, out);
    }

    if (request.method === 'PATCH' && m) {
      const trackerId = decodeURIComponent(m[1]);
      if (!/^[A-Za-z0-9-]{1,100}$/.test(trackerId)) return json(400, { error: 'invalid_tracker_id' });
      let body;
      try {
        body = await readJson(request);
      } catch {
        return json(400, { error: 'invalid_json', message: 'Corpo JSON non valido' });
      }
      if (!body || typeof body !== 'object' || Array.isArray(body)) {
        return json(400, { error: 'invalid_body', message: 'Corpo JSON non valido' });
      }
      const pc = parsePostCode(body.destinationPostCode);
      if (pc.error) return json(400, { error: 'invalid_destination_post_code', message: pc.error });
      const cc = parseCountryCode(body.destinationCountryCode);
      if (cc.error) return json(400, { error: 'invalid_destination_country_code', message: cc.error });
      if (!pc.value && !cc.value) {
        return json(400, { error: 'missing_destination_fields', message: 'Fornire almeno uno tra destinationPostCode e destinationCountryCode' });
      }
      const patch = {};
      if (pc.value) patch.destinationPostCode = pc.value;
      if (cc.value) patch.destinationCountryCode = cc.value;
      await ship24(env, `/trackers/${encodeURIComponent(trackerId)}`, { method: 'PATCH', body: JSON.stringify(patch) }, 30000);
      const supplied = { destinationPostCode: pc.value, destinationCountryCode: cc.value };
      const out = await fetchTrackerResults(env, trackerId, supplied);
      if (!out) return json(404, { error: 'tracker_not_found', message: 'Tracker aggiornato ma risultati non trovati' });
      return json(200, out);
    }

    if (request.method === 'POST' && url.pathname === '/api/translate') {
      let body;
      try {
        body = await readJson(request);
      } catch {
        return json(400, { error: 'invalid_json', message: 'Corpo JSON non valido' });
      }
      const targetLang = typeof body?.targetLang === 'string' ? body.targetLang.trim().toLowerCase() : '';
      if (targetLang !== 'it' && targetLang !== 'en') {
        return json(400, { error: 'invalid_target_lang', message: "targetLang deve essere 'it' o 'en'" });
      }
      const texts = body?.texts;
      if (!Array.isArray(texts) || texts.length > 30 || !texts.every((t) => typeof t === 'string' && t.length <= 500)) {
        return json(400, { error: 'invalid_texts', message: 'texts deve essere un array di massimo 30 stringhe (max 500 caratteri ciascuna)' });
      }
      const translations = await translateMany(texts, targetLang);
      return json(200, { targetLang, translations });
    }

    return json(404, { error: 'not_found' });
  } catch (err) {
    const { status, body } = ship24ErrorPayload(err);
    return json(status, body);
  }
}

export default {
  fetch(request, env) {
    return handle(request, env);
  },
};
