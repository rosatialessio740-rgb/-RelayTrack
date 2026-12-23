// Archivio locale su dispositivo (AsyncStorage). Nessun account, nessun server di dati.
import AsyncStorage from '@react-native-async-storage/async-storage';
import type { AppNotification, LocalProfile, Shipment, ShipmentEvent, StatusCategory, TrackResult } from './types';

const KEYS = {
  shipments: 'relaytrack.local.shipments',
  events: 'relaytrack.local.events',
  notifications: 'relaytrack.local.notifications',
  profile: 'relaytrack.local.profile',
  apiUrl: 'relaytrack.local.apiUrl',
} as const;

export const DEFAULT_PROFILE: LocalProfile = {
  full_name: null,
  location_label: null,
  language: 'it',
  notifications_enabled: true,
};

type Listener = () => void;
const listeners = new Set<Listener>();

export function subscribeStorage(listener: Listener): () => void {
  listeners.add(listener);
  return () => {
    listeners.delete(listener);
  };
}

function emit() {
  listeners.forEach((l) => l());
}

async function readJson<T>(key: string, fallback: T): Promise<T> {
  try {
    const raw = await AsyncStorage.getItem(key);
    return raw ? (JSON.parse(raw) as T) : fallback;
  } catch {
    return fallback;
  }
}

async function writeJson(key: string, value: unknown): Promise<void> {
  await AsyncStorage.setItem(key, JSON.stringify(value));
}

function newId(): string {
  return `${Date.now().toString(36)}-${Math.random().toString(36).slice(2, 10)}`;
}

// ---------- Profilo ----------
export async function getProfile(): Promise<LocalProfile> {
  const p = await readJson<Partial<LocalProfile>>(KEYS.profile, {});
  return { ...DEFAULT_PROFILE, ...p };
}

export async function saveProfile(patch: Partial<LocalProfile>): Promise<LocalProfile> {
  const next = { ...(await getProfile()), ...patch };
  await writeJson(KEYS.profile, next);
  emit();
  return next;
}

// ---------- URL backend ----------
export async function getApiUrlOverride(): Promise<string | null> {
  return AsyncStorage.getItem(KEYS.apiUrl);
}

export async function setApiUrlOverride(url: string | null): Promise<void> {
  if (url && url.trim()) await AsyncStorage.setItem(KEYS.apiUrl, url.trim().replace(/\/+$/, ''));
  else await AsyncStorage.removeItem(KEYS.apiUrl);
  emit();
}

// ---------- Spedizioni ----------
export async function listShipments(): Promise<Shipment[]> {
  const list = await readJson<Shipment[]>(KEYS.shipments, []);
  return [...list].sort((a, b) => Date.parse(b.created_at) - Date.parse(a.created_at));
}

export async function getShipment(id: string): Promise<Shipment | null> {
  const list = await readJson<Shipment[]>(KEYS.shipments, []);
  return list.find((s) => s.id === id) ?? null;
}

export async function findByTrackingNumber(trackingNumber: string): Promise<Shipment | null> {
  const list = await readJson<Shipment[]>(KEYS.shipments, []);
  return list.find((s) => s.tracking_number.toUpperCase() === trackingNumber.toUpperCase()) ?? null;
}

export async function listEvents(shipmentId: string): Promise<ShipmentEvent[]> {
  const all = await readJson<ShipmentEvent[]>(KEYS.events, []);
  return all
    .filter((e) => e.shipment_id === shipmentId)
    .sort((a, b) => (b.occurred_at ? Date.parse(b.occurred_at) : 0) - (a.occurred_at ? Date.parse(a.occurred_at) : 0));
}

const STATUS_LABELS: Record<string, { it: string; en: string }> = {
  info_received: { it: 'Informazioni ricevute', en: 'Info received' },
  in_transit: { it: 'In transito', en: 'In transit' },
  out_for_delivery: { it: 'In consegna', en: 'Out for delivery' },
  failed_attempt: { it: 'Tentativo di consegna fallito', en: 'Failed attempt' },
  available_for_pickup: { it: 'Disponibile per il ritiro', en: 'Available for pickup' },
  delivered: { it: 'Consegnato', en: 'Delivered' },
  exception: { it: 'Problema con la spedizione', en: 'Exception' },
  pending: { it: 'In attesa', en: 'Pending' },
};

async function addNotification(n: Omit<AppNotification, 'id' | 'is_read' | 'created_at'>): Promise<void> {
  const profile = await getProfile();
  if (!profile.notifications_enabled) return;
  const list = await readJson<AppNotification[]>(KEYS.notifications, []);
  list.unshift({ ...n, id: newId(), is_read: false, created_at: new Date().toISOString() });
  await writeJson(KEYS.notifications, list.slice(0, 200));
}

function eventKey(e: { ship24_event_id: string | null; occurred_at: string | null; status_description: string | null }): string {
  return e.ship24_event_id ?? `${e.occurred_at ?? ''}|${e.status_description ?? ''}`;
}

/** Unisce gli eventi restituiti dal backend con quelli salvati, senza duplicati. */
async function mergeEvents(shipmentId: string, result: TrackResult): Promise<number> {
  const all = await readJson<ShipmentEvent[]>(KEYS.events, []);
  const mine = all.filter((e) => e.shipment_id === shipmentId);
  const others = all.filter((e) => e.shipment_id !== shipmentId);
  const byKey = new Map(mine.map((e) => [eventKey(e), e]));
  let added = 0;
  for (const e of result.events) {
    const key = eventKey(e);
    const existing = byKey.get(key);
    if (existing) {
      // aggiorna le coordinate se la geocodifica è riuscita in un secondo momento
      if (existing.latitude == null && e.latitude != null) {
        existing.latitude = e.latitude;
        existing.longitude = e.longitude;
      }
    } else {
      byKey.set(key, { ...e, id: newId(), shipment_id: shipmentId });
      added++;
    }
  }
  await writeJson(KEYS.events, [...others, ...byKey.values()]);
  return added;
}

function applyResult(s: Shipment, r: TrackResult): Shipment {
  return {
    ...s,
    ship24_tracker_id: r.trackerId ?? s.ship24_tracker_id,
    courier_code: r.courierCode ?? s.courier_code,
    courier_name: r.courierName ?? s.courier_name,
    status_milestone: r.statusMilestone ?? s.status_milestone,
    status_category: (r.statusCategory ?? s.status_category) as StatusCategory,
    origin_location: r.originLocation ?? s.origin_location,
    destination_location: r.destinationLocation ?? s.destination_location,
    latest_location: r.latestLocation ?? s.latest_location,
    last_event_at: r.lastEventAt ?? s.last_event_at,
    last_synced_at: r.syncedAt ?? new Date().toISOString(),
    updated_at: new Date().toISOString(),
  };
}

export async function createShipment(trackingNumber: string, title: string | null, result: TrackResult): Promise<Shipment> {
  const now = new Date().toISOString();
  const base: Shipment = {
    id: newId(),
    tracking_number: trackingNumber,
    title,
    ship24_tracker_id: null,
    courier_code: null,
    courier_name: null,
    status_milestone: null,
    status_category: 'pending',
    origin_location: null,
    destination_location: null,
    latest_location: null,
    last_event_at: null,
    last_synced_at: null,
    created_at: now,
    updated_at: now,
  };
  const shipment = applyResult(base, result);
  const list = await readJson<Shipment[]>(KEYS.shipments, []);
  list.push(shipment);
  await writeJson(KEYS.shipments, list);
  await mergeEvents(shipment.id, result);
  const profile = await getProfile();
  const lang = profile.language === 'en' ? 'en' : 'it';
  await addNotification({
    shipment_id: shipment.id,
    title: lang === 'it' ? 'Spedizione aggiunta' : 'Shipment added',
    body: title ? `${title} (${trackingNumber})` : trackingNumber,
  });
  emit();
  return shipment;
}

export async function updateShipmentFromResult(id: string, result: TrackResult): Promise<Shipment | null> {
  const list = await readJson<Shipment[]>(KEYS.shipments, []);
  const idx = list.findIndex((s) => s.id === id);
  if (idx < 0) return null;
  const before = list[idx];
  const after = applyResult(before, result);
  list[idx] = after;
  await writeJson(KEYS.shipments, list);
  const newEvents = await mergeEvents(id, result);
  const changed =
    (before.status_milestone !== null && after.status_milestone !== null && before.status_milestone !== after.status_milestone) ||
    (before.status_milestone === null && newEvents > 0 && after.status_milestone !== null);
  if (changed) {
    const profile = await getProfile();
    const lang = profile.language === 'en' ? 'en' : 'it';
    const label = STATUS_LABELS[after.status_milestone ?? 'pending']?.[lang] ?? after.status_milestone ?? '';
    await addNotification({
      shipment_id: id,
      title: lang === 'it' ? 'Aggiornamento spedizione' : 'Shipment update',
      body: `${after.title || after.tracking_number}: ${label}`,
    });
  }
  emit();
  return after;
}

export async function deleteShipment(id: string): Promise<void> {
  const list = await readJson<Shipment[]>(KEYS.shipments, []);
  await writeJson(KEYS.shipments, list.filter((s) => s.id !== id));
  const events = await readJson<ShipmentEvent[]>(KEYS.events, []);
  await writeJson(KEYS.events, events.filter((e) => e.shipment_id !== id));
  const notes = await readJson<AppNotification[]>(KEYS.notifications, []);
  await writeJson(KEYS.notifications, notes.filter((n) => n.shipment_id !== id));
  emit();
}

// ---------- Notifiche ----------
export async function listNotifications(): Promise<AppNotification[]> {
  return readJson<AppNotification[]>(KEYS.notifications, []);
}

export async function markNotificationRead(id: string): Promise<void> {
  const list = await readJson<AppNotification[]>(KEYS.notifications, []);
  await writeJson(KEYS.notifications, list.map((n) => (n.id === id ? { ...n, is_read: true } : n)));
  emit();
}

export async function markAllNotificationsRead(): Promise<void> {
  const list = await readJson<AppNotification[]>(KEYS.notifications, []);
  await writeJson(KEYS.notifications, list.map((n) => ({ ...n, is_read: true })));
  emit();
}

/** Cancella spedizioni, eventi, notifiche e profilo locali. */
export async function clearAllLocalData(): Promise<void> {
  await AsyncStorage.multiRemove([KEYS.shipments, KEYS.events, KEYS.notifications, KEYS.profile]);
  emit();
}

