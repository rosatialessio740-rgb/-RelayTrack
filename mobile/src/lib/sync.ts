// Sincronizzazione delle spedizioni locali con il backend locale Ship24.
import { ApiError, getTrackerResults, trackShipment } from './api';
import { listShipments, updateShipmentFromResult } from './storage';
import type { Shipment } from './types';

const MIN_SYNC_INTERVAL_MS = 10 * 60 * 1000;

export interface SyncSummary {
  synced: number;
  skipped: number;
  errors: { shipmentId: string; code: string; message: string }[];
}

async function refreshOne(s: Shipment): Promise<void> {
  const result = s.ship24_tracker_id
    ? await getTrackerResults(s.ship24_tracker_id)
    : await trackShipment({ trackingNumber: s.tracking_number });
  await updateShipmentFromResult(s.id, result);
}

export async function syncShipment(id: string): Promise<SyncSummary> {
  const s = (await listShipments()).find((x) => x.id === id);
  const summary: SyncSummary = { synced: 0, skipped: 0, errors: [] };
  if (!s) return summary;
  try {
    await refreshOne(s);
    summary.synced++;
  } catch (err) {
    summary.errors.push({
      shipmentId: id,
      code: err instanceof ApiError ? err.code : 'internal_error',
      message: err instanceof Error ? err.message : 'Errore',
    });
  }
  return summary;
}

export async function syncActiveShipments(options: { force?: boolean } = {}): Promise<SyncSummary> {
  const summary: SyncSummary = { synced: 0, skipped: 0, errors: [] };
  const now = Date.now();
  const list = (await listShipments()).filter((s) => s.status_category !== 'delivered');
  for (const s of list.slice(0, 15)) {
    const last = s.last_synced_at ? Date.parse(s.last_synced_at) : 0;
    if (!options.force && last && now - last < MIN_SYNC_INTERVAL_MS) {
      summary.skipped++;
      continue;
    }
    try {
      await refreshOne(s);
      summary.synced++;
    } catch (err) {
      const code = err instanceof ApiError ? err.code : 'internal_error';
      summary.errors.push({ shipmentId: s.id, code, message: err instanceof Error ? err.message : 'Errore' });
      if (['rate_limited', 'quota_limit_reached', 'auth_invalid_api_key', 'backend_unreachable', 'ship24_key_missing'].includes(code)) break;
    }
  }
  return summary;
}
