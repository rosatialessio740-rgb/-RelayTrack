// POST /functions/v1/sync-shipments
// Body opzionale: { shipmentId?: string, force?: boolean }
// Aggiorna le spedizioni attive dell'utente con GET /trackers/:trackerId/results.
import { handleOptions, jsonResponse } from "../_shared/cors.ts";
import { adminClient, authenticate } from "../_shared/supabase.ts";
import {
  applyTracking,
  createTrackerAndTrack,
  getTrackerResults,
  notifyStatusChange,
  ship24ErrorResponse,
  Ship24Error,
  type ShipmentRow,
} from "../_shared/ship24.ts";

const MIN_SYNC_INTERVAL_MS = 10 * 60 * 1000; // non risincronizza la stessa spedizione più di una volta ogni 10 minuti
const MAX_PER_RUN = 15;

Deno.serve(async (req) => {
  const preflight = handleOptions(req);
  if (preflight) return preflight;
  if (req.method !== "POST") return jsonResponse({ error: "method_not_allowed" }, 405);

  try {
    const user = await authenticate(req);
    if (!user) return jsonResponse({ error: "unauthorized", message: "Sessione non valida" }, 401);

    const payload = (await req.json().catch(() => ({}))) as { shipmentId?: string; force?: boolean };
    const admin = adminClient();

    let query = admin
      .from("shipments")
      .select("*, last_synced_at")
      .eq("user_id", user.id)
      .eq("is_archived", false)
      .order("last_synced_at", { ascending: true, nullsFirst: true })
      .limit(MAX_PER_RUN);
    if (payload.shipmentId) {
      query = admin.from("shipments").select("*, last_synced_at").eq("user_id", user.id).eq("id", payload.shipmentId).limit(1);
    } else {
      query = query.neq("status_category", "delivered");
    }
    const { data: rows, error } = await query;
    if (error) return jsonResponse({ error: "db_error", message: error.message }, 500);

    const summary = { synced: 0, skipped: 0, changed: 0, newEvents: 0, errors: [] as { shipmentId: string; code: string; message: string }[] };
    const now = Date.now();

    for (const row of (rows ?? []) as (ShipmentRow & { last_synced_at: string | null })[]) {
      const last = row.last_synced_at ? Date.parse(row.last_synced_at) : 0;
      const minInterval = payload.shipmentId ? 60 * 1000 : MIN_SYNC_INTERVAL_MS;
      if (!payload.force && last && now - last < minInterval) {
        summary.skipped++;
        continue;
      }
      try {
        let trackings;
        if (row.ship24_tracker_id) {
          trackings = await getTrackerResults(row.ship24_tracker_id);
        } else {
          // Tracker mai creato (es. errore precedente): lo crea con lo stesso clientTrackerId.
          trackings = await createTrackerAndTrack({ trackingNumber: row.tracking_number, clientTrackerId: row.id, shipmentReference: row.id });
        }
        if (trackings[0]) {
          const result = await applyTracking(admin, row, trackings[0]);
          summary.newEvents += result.newEvents;
          if (result.statusChanged || (result.newEvents > 0 && row.status_milestone === null)) {
            summary.changed++;
            await notifyStatusChange(admin, row, result.milestone);
          }
        } else {
          await admin.from("shipments").update({ last_synced_at: new Date().toISOString() }).eq("id", row.id);
        }
        summary.synced++;
      } catch (err) {
        const code = err instanceof Ship24Error ? err.code : "internal_error";
        const message = err instanceof Error ? err.message : "Errore";
        summary.errors.push({ shipmentId: row.id, code, message });
        if (err instanceof Ship24Error && (err.status === 429 || err.status === 403 || err.status === 401)) {
          break; // limite o quota: interrompe il ciclo per non peggiorare la situazione
        }
      }
    }
    return jsonResponse(summary, 200);
  } catch (err) {
    const mapped = ship24ErrorResponse(err);
    return jsonResponse(mapped.body, mapped.status);
  }
});
