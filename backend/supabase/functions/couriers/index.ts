// GET /functions/v1/couriers
// Restituisce l'elenco dei corrieri supportati da Ship24 (GET /couriers), con cache in memoria di 12 ore.
import { handleOptions, jsonResponse } from "../_shared/cors.ts";
import { authenticate } from "../_shared/supabase.ts";
import { listCouriers, ship24ErrorResponse, type Ship24Courier } from "../_shared/ship24.ts";

let cache: { at: number; couriers: Ship24Courier[] } | null = null;
const TTL = 12 * 60 * 60 * 1000;

Deno.serve(async (req) => {
  const preflight = handleOptions(req);
  if (preflight) return preflight;
  try {
    const user = await authenticate(req);
    if (!user) return jsonResponse({ error: "unauthorized" }, 401);
    if (!cache || Date.now() - cache.at > TTL) {
      const couriers = await listCouriers();
      cache = { at: Date.now(), couriers };
    }
    return jsonResponse({ couriers: cache.couriers.filter((c) => !c.isDeprecated) }, 200);
  } catch (err) {
    const mapped = ship24ErrorResponse(err);
    return jsonResponse(mapped.body, mapped.status);
  }
});
