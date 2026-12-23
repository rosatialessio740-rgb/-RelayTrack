// POST /functions/v1/ship24-webhook
// Riceve i webhook Ship24. Ship24 invia "Authorization: Bearer <Webhook Secret>".
// Il segreto va salvato come SHIP24_WEBHOOK_SECRET nei secrets della funzione.
import { handleOptions, jsonResponse } from "../_shared/cors.ts";
import { adminClient } from "../_shared/supabase.ts";
import { applyTracking, notifyStatusChange, type ShipmentRow, type Ship24Tracking } from "../_shared/ship24.ts";

function safeEqual(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return diff === 0;
}

Deno.serve(async (req) => {
  const preflight = handleOptions(req);
  if (preflight) return preflight;
  if (req.method !== "POST") return jsonResponse({ error: "method_not_allowed" }, 405);

  const secret = Deno.env.get("SHIP24_WEBHOOK_SECRET");
  if (!secret) return jsonResponse({ error: "webhook_secret_missing" }, 503);
  const provided = (req.headers.get("Authorization") ?? "").replace(/^Bearer\s+/i, "").trim();
  if (!provided || !safeEqual(provided, secret)) return jsonResponse({ error: "unauthorized" }, 401);

  try {
    const body = (await req.json().catch(() => null)) as { trackings?: Ship24Tracking[] } | null;
    const trackings = body?.trackings ?? [];
    const admin = adminClient();
    let updated = 0;

    for (const tracking of trackings) {
      const trackerId = tracking?.tracker?.trackerId;
      const clientTrackerId = tracking?.tracker?.clientTrackerId;
      if (!trackerId && !clientTrackerId) continue;

      let rows: ShipmentRow[] = [];
      if (trackerId) {
        const { data } = await admin.from("shipments").select("*").eq("ship24_tracker_id", trackerId);
        rows = (data ?? []) as ShipmentRow[];
      }
      if (!rows.length && clientTrackerId && /^[0-9a-f-]{36}$/i.test(clientTrackerId)) {
        const { data } = await admin.from("shipments").select("*").eq("id", clientTrackerId);
        rows = (data ?? []) as ShipmentRow[];
      }

      for (const row of rows) {
        const result = await applyTracking(admin, row, tracking, { geocode: true });
        if (result.statusChanged || (result.newEvents > 0 && row.status_milestone === null)) {
          await notifyStatusChange(admin, row, result.milestone);
        }
        updated++;
      }
    }
    return jsonResponse({ received: trackings.length, updated }, 200);
  } catch (err) {
    console.error("webhook", err);
    return jsonResponse({ error: "internal_error" }, 500);
  }
});
