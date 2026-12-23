// Client Supabase lato server.
// SUPABASE_SECRET_KEY è un segreto della funzione e non deve mai arrivare al client.
import { createClient, type SupabaseClient, type User } from "npm:@supabase/supabase-js@2";

export function getSupabaseUrl(): string {
  const url = Deno.env.get("SUPABASE_URL");
  if (!url) throw new Error("SUPABASE_URL non configurato");
  return url;
}

function readSecretKey(): string {
  const direct = Deno.env.get("SUPABASE_SECRET_KEY");
  if (direct) return direct;
  // Progetti recenti: Supabase espone le chiavi segrete come JSON {"default": "sb_secret_..."}
  const bundle = Deno.env.get("SUPABASE_SECRET_KEYS");
  if (bundle) {
    try {
      const parsed = JSON.parse(bundle) as Record<string, string>;
      if (parsed.default) return parsed.default;
      const first = Object.values(parsed)[0];
      if (first) return first;
    } catch {
      // ignora JSON non valido
    }
  }
  // Compatibilità con la chiave legacy service_role.
  const legacy = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (legacy) return legacy;
  throw new Error("SUPABASE_SECRET_KEY non configurato");
}

function readPublishableKey(): string {
  const direct = Deno.env.get("SUPABASE_ANON_KEY") ?? Deno.env.get("SUPABASE_PUBLISHABLE_KEY");
  if (direct) return direct;
  const bundle = Deno.env.get("SUPABASE_PUBLISHABLE_KEYS");
  if (bundle) {
    try {
      const parsed = JSON.parse(bundle) as Record<string, string>;
      if (parsed.default) return parsed.default;
    } catch {
      // ignora
    }
  }
  // In mancanza della chiave pubblica si usa la chiave server solo per validare il token.
  return readSecretKey();
}

/** Client con privilegi server (bypassa RLS). Usare solo dopo aver verificato l'utente. */
export function adminClient(): SupabaseClient {
  return createClient(getSupabaseUrl(), readSecretKey(), {
    auth: { persistSession: false, autoRefreshToken: false },
  });
}

/** Verifica il JWT presente nell'header Authorization e restituisce l'utente, oppure null. */
export async function authenticate(req: Request): Promise<User | null> {
  const header = req.headers.get("Authorization") ?? "";
  const token = header.replace(/^Bearer\s+/i, "").trim();
  if (!token) return null;
  const client = createClient(getSupabaseUrl(), readPublishableKey(), {
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data, error } = await client.auth.getUser(token);
  if (error || !data?.user) return null;
  return data.user;
}
