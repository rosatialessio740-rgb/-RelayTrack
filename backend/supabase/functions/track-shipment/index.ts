// POST /functions/v1/track-shipment
// Body: { trackingNumber, title?, courierCode?, destinationCountryCode?, destinationPostCode?, originCountryCode? }
// Registra la spedizione dell'utente autenticato su Ship24 e salva stato + eventi.
import { handleOptions, jsonResponse } from "../_shared/cors.ts";
import { adminClient, authenticate } from "../_shared/supabase.ts";
import {
  applyTracking,
  createTrackerAndTrack,
  notifyStatusChange,
  ship24ErrorResponse,
  type ShipmentRow,
} from "../_shared/ship24.ts";

const TRACKING_RE = /^[A-Za-z0-9][A-Za-z0-9\-\s]{2,62}[A-Za-z0-9]$/;

Deno.serve(async (req) => {
  const preflight = handleOptions(req);
  if (preflight) return preflight;
  if (req.method !== "POST") return jsonResponse({ error: "method_not_allowed" }, 405);

  try {
    const user = await authenticate(req);
    if (!user) return jsonResponse({ error: "unauthorized", message: "Sessione non valida" }, 401);

    const payload = await req.json().catch(() => ({})) as Record<string, unknown>;
    const trackingNumber = String(payload.trackingNumber ?? "").trim().replace(/\s+/g, "");
    if (!TRACKING_RE.test(trackingNumber)) {
      return jsonResponse({ error: "invalid_tracking_number", message: "Codice di tracking non valido" }, 400);
    }
    const title = typeof payload.title === "string" && payload.title.trim() ? payload.title.trim().slice(0, 120) : null;
    const courierCode = typeof payload.courierCode === "string" && payload.courierCode.trim() ? [payload.courierCode.trim()] : undefined;

    const admin = adminClient();

    const { data: duplicate } = await admin
      .from("shipments")
      .select("id")
      .eq("user_id", user.id)
      .eq("tracking_number", trackingNumber)
      .maybeSingle();
    if (duplicate) {
      return jsonResponse({ error: "already_exists", message: "Spedizione già presente", shipmentId: duplicate.id }, 409);
    }

    const { data: inserted, error: insertError } = await admin
      .from("shipments")
      .insert({ user_id: user.id, tracking_number: trackingNumber, title, status_category: "pending" })
      .select("*")
      .single();
    if (insertError || !inserted) {
      return jsonResponse({ error: "db_error", message: insertError?.message ?? "Inserimento fallito" }, 500);
    }
    const shipment = inserted as ShipmentRow;

    let trackings;
    try {
      trackings = await createTrackerAndTrack({
        trackingNumber,
        clientTrackerId: shipment.id,
        shipmentReference: shipment.id,
        courierCode,
        destinationCountryCode: typeof payload.destinationCountryCode === "string" ? payload.destinationCountryCode : undefined,
        destinationPostCode: typeof payload.destinationPostCode === "string" ? payload.destinationPostCode : undefined,
        originCountryCode: typeof payload.originCountryCode === "string" ? payload.originCountryCode : undefined,
      });
    } catch (err) {
      // Ship24 non ha accettato la richiesta: rimuoviamo la riga appena creata per non lasciare spedizioni orfane.
      await admin.from("shipments").delete().eq("id", shipment.id);
      const mapped = ship24ErrorResponse(err);
      return jsonResponse(mapped.body, mapped.status);
    }

    let result = { statusChanged: false, newEvents: 0, category: "pending", milestone: null as string | null };
    if (trackings[0]) {
      result = await applyTracking(admin, shipment, trackings[0]);
    } else {
      await admin.from("shipments").update({ last_synced_at: new Date().toISOString() }).eq("id", shipment.id);
    }

    await admin.from("notifications").insert({
      user_id: user.id,
      shipment_id: shipment.id,
      title: "Spedizione aggiunta",
      body: title ? `${title} (${trackingNumber})` : trackingNumber,
    });
    if (result.statusChanged) {
      await notifyStatusChange(admin, shipment, result.milestone);
    }

    const { data: saved } = await admin.from("shipments").select("*").eq("id", shipment.id).single();
    return jsonResponse({ shipment: saved, newEvents: result.newEvents }, 201);
  } catch (err) {
    const mapped = ship24ErrorResponse(err);
    return jsonResponse(mapped.body, mapped.status);
  }
});
