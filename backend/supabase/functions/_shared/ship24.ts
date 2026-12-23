// Client Ship24 Tracking API v1 (solo lato server).
// Riferimento verificato: https://docs.ship24.com/assets/openapi/ship24-tracking-api.yaml
// Base URL: https://api.ship24.com/public/v1 — Authorization: Bearer <SHIP24_API_KEY>
import type { SupabaseClient } from "npm:@supabase/supabase-js@2";

export const SHIP24_BASE_URL = "https://api.ship24.com/public/v1";

export type StatusCategory = "pending" | "on_delivery" | "delivered" | "exception";

export interface Ship24Tracker {
  trackerId: string;
  trackingNumber: string;
  shipmentReference?: string | null;
  clientTrackerId?: string | null;
  courierCode?: string[] | null;
  isSubscribed?: boolean;
  isTracked?: boolean;
  createdAt?: string;
}

export interface Ship24Shipment {
  shipmentId?: string;
  statusCode?: string | null;
  statusCategory?: string | null;
  statusMilestone?: string | null;
  originCountryCode?: string | null;
  destinationCountryCode?: string | null;
  delivery?: {
    estimatedDeliveryDate?: string | null;
    service?: string | null;
    signedBy?: string | null;
  } | null;
}

export interface Ship24Event {
  eventId?: string;
  trackingNumber?: string;
  eventTrackingNumber?: string;
  status?: string | null;
  occurrenceDatetime?: string | null;
  order?: number | null;
  location?: string | null;
  sourceCode?: string | null;
  courierCode?: string | null;
  statusCode?: string | null;
  statusCategory?: string | null;
  statusMilestone?: string | null;
}

export interface Ship24Tracking {
  tracker: Ship24Tracker;
  shipment?: Ship24Shipment | null;
  events?: Ship24Event[] | null;
  statistics?: Record<string, unknown> | null;
}

export interface Ship24Courier {
  courierCode: string;
  courierName: string;
  website?: string | null;
  isPost?: boolean;
  countryCode?: string | null;
  requiredFields?: string[] | null;
  isDeprecated?: boolean;
}

export class Ship24Error extends Error {
  status: number;
  code: string;
  retryAfterSeconds?: number;
  constructor(status: number, code: string, message: string, retryAfterSeconds?: number) {
    super(message);
    this.status = status;
    this.code = code;
    this.retryAfterSeconds = retryAfterSeconds;
  }
}

const sleep = (ms: number) => new Promise((resolve) => setTimeout(resolve, ms));

function apiKey(): string {
  const key = Deno.env.get("SHIP24_API_KEY");
  if (!key) throw new Ship24Error(500, "ship24_key_missing", "SHIP24_API_KEY non configurata sul server");
  return key;
}

async function parseError(res: Response): Promise<Ship24Error> {
  let code = `http_${res.status}`;
  let message = res.statusText || "Errore Ship24";
  try {
    const text = await res.text();
    try {
      const body = JSON.parse(text) as { errors?: { code?: string; message?: string }[]; message?: string };
      const first = body.errors?.[0];
      if (first?.code) code = first.code;
      if (first?.message) message = first.message;
      else if (body.message) message = body.message;
      else if (text) message = text.slice(0, 300);
    } catch {
      if (text) message = text.slice(0, 300);
    }
  } catch {
    // corpo non leggibile
  }
  if (res.status === 401) code = code.startsWith("http_") ? "auth_invalid_api_key" : code;
  if (res.status === 403 && code.startsWith("http_")) code = "quota_limit_reached";
  if (res.status === 429) code = "rate_limited";
  const retryAfter = Number(res.headers.get("Retry-After") ?? res.headers.get("RateLimit-Reset") ?? "");
  return new Ship24Error(res.status, code, message, Number.isFinite(retryAfter) && retryAfter > 0 ? retryAfter : undefined);
}

/**
 * Esegue una richiesta Ship24 rispettando i limiti:
 * - se RateLimit-Remaining è 0 attende RateLimit-Reset secondi;
 * - su 429 / 5xx ritenta con backoff esponenziale (max 3 tentativi).
 */
async function ship24Fetch<T>(path: string, init: RequestInit = {}, timeoutMs = 70000): Promise<T> {
  const maxAttempts = 3;
  let lastError: Ship24Error | null = null;
  for (let attempt = 1; attempt <= maxAttempts; attempt++) {
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), timeoutMs);
    let res: Response;
    try {
      res = await fetch(`${SHIP24_BASE_URL}${path}`, {
        ...init,
        signal: controller.signal,
        headers: {
          Authorization: `Bearer ${apiKey()}`,
          "Content-Type": "application/json; charset=utf-8",
          Accept: "application/json",
          ...(init.headers ?? {}),
        },
      });
    } catch (err) {
      clearTimeout(timer);
      const aborted = err instanceof DOMException && err.name === "AbortError";
      lastError = new Ship24Error(504, aborted ? "ship24_timeout" : "ship24_network_error", aborted ? "Ship24 non ha risposto in tempo" : "Errore di rete verso Ship24");
      if (attempt < maxAttempts) {
        await sleep(500 * 2 ** (attempt - 1));
        continue;
      }
      throw lastError;
    }
    clearTimeout(timer);

    if (res.ok) {
      const remaining = Number(res.headers.get("RateLimit-Remaining") ?? "1");
      const reset = Number(res.headers.get("RateLimit-Reset") ?? "1");
      if (remaining === 0 && Number.isFinite(reset) && reset > 0) {
        await sleep(Math.min(reset, 2) * 1000);
      }
      return (await res.json()) as T;
    }

    const error = await parseError(res);
    lastError = error;
    const retryable = res.status === 429 || res.status >= 500 || res.status === 409;
    if (retryable && attempt < maxAttempts) {
      const wait = error.retryAfterSeconds ? Math.min(error.retryAfterSeconds, 5) * 1000 : 700 * 2 ** (attempt - 1);
      await sleep(wait);
      continue;
    }
    throw error;
  }
  throw lastError ?? new Ship24Error(500, "ship24_unknown", "Errore Ship24 sconosciuto");
}

export interface CreateTrackerInput {
  trackingNumber: string;
  clientTrackerId?: string;
  shipmentReference?: string;
  courierCode?: string[];
  destinationCountryCode?: string;
  destinationPostCode?: string;
  originCountryCode?: string;
}

/** POST /trackers/track — crea il tracker (idempotente) e restituisce i risultati. */
export async function createTrackerAndTrack(input: CreateTrackerInput): Promise<Ship24Tracking[]> {
  const body: Record<string, unknown> = { trackingNumber: input.trackingNumber };
  if (input.clientTrackerId) body.clientTrackerId = input.clientTrackerId;
  if (input.shipmentReference) body.shipmentReference = input.shipmentReference;
  if (input.courierCode?.length) body.courierCode = input.courierCode.slice(0, 3);
  if (input.destinationCountryCode) body.destinationCountryCode = input.destinationCountryCode;
  if (input.destinationPostCode) body.destinationPostCode = input.destinationPostCode;
  if (input.originCountryCode) body.originCountryCode = input.originCountryCode;
  const res = await ship24Fetch<{ data?: { trackings?: Ship24Tracking[] } }>("/trackers/track", {
    method: "POST",
    body: JSON.stringify(body),
  });
  return res.data?.trackings ?? [];
}

/** GET /trackers/:trackerId/results — risultati di un tracker esistente (non consuma quota di creazione). */
export async function getTrackerResults(trackerId: string): Promise<Ship24Tracking[]> {
  const res = await ship24Fetch<{ data?: { trackings?: Ship24Tracking[] } }>(
    `/trackers/${encodeURIComponent(trackerId)}/results`,
    { method: "GET" },
    30000,
  );
  return res.data?.trackings ?? [];
}

/** GET /couriers — elenco corrieri supportati. */
export async function listCouriers(): Promise<Ship24Courier[]> {
  const res = await ship24Fetch<{ data?: { couriers?: Ship24Courier[] } }>("/couriers", { method: "GET" }, 30000);
  return res.data?.couriers ?? [];
}

/** Mappa lo statusMilestone Ship24 sulle 4 categorie usate dall'app. */
export function mapMilestone(milestone: string | null | undefined): StatusCategory {
  switch ((milestone ?? "").toLowerCase()) {
    case "delivered":
      return "delivered";
    case "out_for_delivery":
    case "available_for_pickup":
    case "failed_attempt":
      return "on_delivery";
    case "exception":
      return "exception";
    case "in_transit":
    case "info_received":
    case "pending":
    default:
      return "pending";
  }
}

/** Converte occurrenceDatetime (logistic-date-time) in ISO, se interpretabile. */
export function toIso(value: string | null | undefined): string | null {
  if (!value) return null;
  const d = new Date(value.length === 10 ? `${value}T00:00:00Z` : value);
  return Number.isNaN(d.getTime()) ? null : d.toISOString();
}

export function sortEvents(events: Ship24Event[]): Ship24Event[] {
  return [...events].sort((a, b) => {
    const ta = toIso(a.occurrenceDatetime);
    const tb = toIso(b.occurrenceDatetime);
    const diff = (tb ? Date.parse(tb) : 0) - (ta ? Date.parse(ta) : 0);
    if (diff !== 0) return diff;
    return (b.order ?? 0) - (a.order ?? 0);
  });
}

/**
 * Geocodifica SOLO una località testuale realmente restituita da Ship24,
 * tramite OpenStreetMap Nominatim. Restituisce null se non risolvibile.
 * Non genera mai coordinate.
 */
export async function geocodeLocation(
  admin: SupabaseClient,
  location: string | null | undefined,
): Promise<{ latitude: number; longitude: number } | null> {
  const query = (location ?? "").trim();
  if (query.length < 2) return null;
  if (Deno.env.get("GEOCODING_ENABLED") === "false") return null;

  const { data: cached } = await admin
    .from("geocode_cache")
    .select("latitude, longitude, resolved")
    .eq("query", query)
    .maybeSingle();
  if (cached) {
    if (cached.resolved && cached.latitude != null && cached.longitude != null) {
      return { latitude: cached.latitude, longitude: cached.longitude };
    }
    return null;
  }

  try {
    const url = new URL("https://nominatim.openstreetmap.org/search");
    url.searchParams.set("q", query);
    url.searchParams.set("format", "jsonv2");
    url.searchParams.set("limit", "1");
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), 8000);
    const res = await fetch(url, {
      signal: controller.signal,
      headers: {
        "User-Agent": "RelayTrack/1.0 (shipment tracking app; contact via app owner)",
        Accept: "application/json",
      },
    });
    clearTimeout(timer);
    if (!res.ok) return null;
    const rows = (await res.json()) as { lat?: string; lon?: string }[];
    const lat = rows?.[0]?.lat ? Number(rows[0].lat) : NaN;
    const lon = rows?.[0]?.lon ? Number(rows[0].lon) : NaN;
    const ok = Number.isFinite(lat) && Number.isFinite(lon);
    await admin.from("geocode_cache").upsert({
      query,
      latitude: ok ? lat : null,
      longitude: ok ? lon : null,
      resolved: ok,
    });
    return ok ? { latitude: lat, longitude: lon } : null;
  } catch {
    return null;
  }
}

export interface ShipmentRow {
  id: string;
  user_id: string;
  tracking_number: string;
  title: string | null;
  ship24_tracker_id: string | null;
  courier_code: string | null;
  courier_name: string | null;
  status_milestone: string | null;
  status_category: StatusCategory;
  origin_location: string | null;
  destination_location: string | null;
  latest_location: string | null;
  last_event_at: string | null;
}

let courierNameCache: Map<string, string> | null = null;

async function courierName(code: string | null): Promise<string | null> {
  if (!code) return null;
  if (!courierNameCache) {
    try {
      const list = await listCouriers();
      courierNameCache = new Map(list.map((c) => [c.courierCode, c.courierName]));
    } catch {
      courierNameCache = new Map();
    }
  }
  return courierNameCache.get(code) ?? code;
}

/**
 * Applica un tracking Ship24 a una spedizione: aggiorna stato/corriere,
 * inserisce solo gli eventi nuovi e restituisce se lo stato è cambiato e quanti eventi nuovi.
 */
export async function applyTracking(
  admin: SupabaseClient,
  shipment: ShipmentRow,
  tracking: Ship24Tracking,
  options: { geocode?: boolean } = {},
): Promise<{ statusChanged: boolean; newEvents: number; category: StatusCategory; milestone: string | null }> {
  const events = sortEvents(tracking.events ?? []);
  const milestone = tracking.shipment?.statusMilestone ?? events[0]?.statusMilestone ?? null;
  const category = mapMilestone(milestone);

  const { data: existing } = await admin
    .from("shipment_events")
    .select("ship24_event_id, occurred_at, status_description")
    .eq("shipment_id", shipment.id);
  const known = new Set((existing ?? []).map((e: { ship24_event_id: string | null }) => e.ship24_event_id).filter(Boolean));
  const knownFallback = new Set(
    (existing ?? []).map((e: { occurred_at: string | null; status_description: string | null }) => `${e.occurred_at ?? ""}|${e.status_description ?? ""}`),
  );

  const fresh = events.filter((e) => {
    if (e.eventId) return !known.has(e.eventId);
    return !knownFallback.has(`${toIso(e.occurrenceDatetime) ?? ""}|${e.status ?? ""}`);
  });

  // Geocodifica al massimo 8 località nuove per chiamata, per rispettare Nominatim (1 req/s).
  let geocoded = 0;
  const rows = [];
  for (const e of fresh) {
    let coords: { latitude: number; longitude: number } | null = null;
    if ((options.geocode ?? true) && e.location && geocoded < 8) {
      coords = await geocodeLocation(admin, e.location);
      geocoded++;
      await sleep(1100);
    }
    rows.push({
      shipment_id: shipment.id,
      user_id: shipment.user_id,
      ship24_event_id: e.eventId ?? null,
      status_milestone: e.statusMilestone ?? null,
      status_description: e.status ?? null,
      location: e.location ?? null,
      occurred_at: toIso(e.occurrenceDatetime),
      courier_code: e.courierCode ?? null,
      latitude: coords?.latitude ?? null,
      longitude: coords?.longitude ?? null,
      raw_payload: e,
    });
  }
  if (rows.length) {
    const { error } = await admin.from("shipment_events").insert(rows);
    if (error) console.error("insert events", error.message);
  }

  // Completa la geocodifica di eventi già salvati ma senza coordinate (max 4).
  if (options.geocode ?? true) {
    const { data: missing } = await admin
      .from("shipment_events")
      .select("id, location")
      .eq("shipment_id", shipment.id)
      .is("latitude", null)
      .not("location", "is", null)
      .limit(4);
    for (const m of missing ?? []) {
      const coords = await geocodeLocation(admin, m.location as string);
      if (coords) {
        await admin.from("shipment_events").update({ latitude: coords.latitude, longitude: coords.longitude }).eq("id", m.id);
      }
      await sleep(1100);
    }
  }

  const latest = events[0];
  const detectedCourier = latest?.courierCode ?? events.find((e) => e.courierCode)?.courierCode ?? tracking.tracker.courierCode?.[0] ?? null;
  const courierCode = detectedCourier ?? shipment.courier_code;
  const name = courierCode && courierCode !== shipment.courier_code ? await courierName(courierCode) : shipment.courier_name ?? (await courierName(courierCode));

  const update = {
    ship24_tracker_id: tracking.tracker.trackerId ?? shipment.ship24_tracker_id,
    courier_code: courierCode,
    courier_name: name,
    status_milestone: milestone,
    status_category: category,
    origin_location: tracking.shipment?.originCountryCode ?? shipment.origin_location,
    destination_location: tracking.shipment?.destinationCountryCode ?? shipment.destination_location,
    latest_location: latest?.location ?? shipment.latest_location,
    last_event_at: toIso(latest?.occurrenceDatetime) ?? shipment.last_event_at,
    last_synced_at: new Date().toISOString(),
  };
  const { error: upErr } = await admin.from("shipments").update(update).eq("id", shipment.id);
  if (upErr) console.error("update shipment", upErr.message);

  const previous = shipment.status_milestone ?? null;
  const statusChanged = milestone !== null && previous !== null && previous !== milestone;
  return { statusChanged, newEvents: rows.length, category, milestone };
}

const STATUS_LABELS: Record<string, { it: string; en: string }> = {
  info_received: { it: "Informazioni ricevute", en: "Info received" },
  in_transit: { it: "In transito", en: "In transit" },
  out_for_delivery: { it: "In consegna", en: "Out for delivery" },
  failed_attempt: { it: "Tentativo di consegna fallito", en: "Failed attempt" },
  available_for_pickup: { it: "Disponibile per il ritiro", en: "Available for pickup" },
  delivered: { it: "Consegnato", en: "Delivered" },
  exception: { it: "Problema con la spedizione", en: "Exception" },
  pending: { it: "In attesa", en: "Pending" },
};

/** Crea la notifica in-app e, se abilitata, invia una push Expo. */
export async function notifyStatusChange(
  admin: SupabaseClient,
  shipment: ShipmentRow,
  milestone: string | null,
): Promise<void> {
  const { data: profile } = await admin
    .from("profiles")
    .select("language, push_enabled, expo_push_token")
    .eq("id", shipment.user_id)
    .maybeSingle();
  const lang: "it" | "en" = profile?.language === "en" ? "en" : "it";
  const label = STATUS_LABELS[milestone ?? "pending"]?.[lang] ?? (milestone ?? "");
  const name = shipment.title || shipment.tracking_number;
  const title = lang === "it" ? "Aggiornamento spedizione" : "Shipment update";
  const body = `${name}: ${label}`;

  await admin.from("notifications").insert({
    user_id: shipment.user_id,
    shipment_id: shipment.id,
    title,
    body,
  });

  const token = profile?.expo_push_token as string | null | undefined;
  if (profile?.push_enabled !== false && token && /^Expo(nent)?PushToken\[/.test(token)) {
    try {
      await fetch("https://exp.host/--/api/v2/push/send", {
        method: "POST",
        headers: { "Content-Type": "application/json", Accept: "application/json" },
        body: JSON.stringify({ to: token, title, body, sound: "default", data: { shipmentId: shipment.id } }),
      });
    } catch (err) {
      console.error("expo push", err);
    }
  }
}

export function ship24ErrorResponse(err: unknown): { status: number; body: Record<string, unknown> } {
  if (err instanceof Ship24Error) {
    const status = err.status === 401 ? 502 : err.status >= 400 && err.status < 600 ? err.status : 502;
    return { status, body: { error: err.code, message: err.message, retryAfterSeconds: err.retryAfterSeconds ?? null } };
  }
  const message = err instanceof Error ? err.message : "Errore interno";
  return { status: 500, body: { error: "internal_error", message } };
}
