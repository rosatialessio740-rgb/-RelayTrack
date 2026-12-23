# DATABASE — RelayTrack (Supabase PostgreSQL)

Migrazione: `backend/supabase/migrations/001_initial_schema.sql`.

## Tabelle

### `profiles`
| Colonna | Tipo | Note |
| --- | --- | --- |
| id | uuid PK | FK `auth.users(id)` ON DELETE CASCADE |
| full_name | text | |
| avatar_url | text | |
| location_label | text | località mostrata nella Home |
| language | text | default `'it'`, check `it`/`en` |
| push_enabled | boolean | default `true` |
| expo_push_token | text | |
| created_at / updated_at | timestamptz | default `now()` |

### `shipments`
| Colonna | Tipo | Note |
| --- | --- | --- |
| id | uuid PK | `gen_random_uuid()` |
| user_id | uuid | FK `auth.users` CASCADE |
| tracking_number | text | 4–64 caratteri |
| title | text | nome facoltativo |
| ship24_tracker_id | text | id tracker Ship24 |
| courier_code / courier_name | text | rilevati da Ship24 |
| status_milestone | text | milestone Ship24 |
| status_category | text | `pending`, `on_delivery`, `delivered`, `exception` |
| origin_location / destination_location | text | codici paese rilevati |
| latest_location | text | località dell'ultimo evento |
| last_event_at / last_synced_at | timestamptz | |
| is_archived | boolean | default `false` |
| created_at / updated_at | timestamptz | |
| | | UNIQUE (`user_id`, `tracking_number`) |

### `shipment_events`
`id`, `shipment_id` (FK shipments CASCADE), `user_id` (FK auth.users), `ship24_event_id`, `status_milestone`, `status_description`, `location`, `occurred_at`, `courier_code`, `latitude`, `longitude` (solo da geocodifica di località reali), `raw_payload jsonb`, `created_at`.
Indice unico parziale `(shipment_id, ship24_event_id)`.

### `notifications`
`id`, `user_id`, `shipment_id` (FK shipments CASCADE), `title`, `body`, `is_read` (default false), `created_at`.

### `geocode_cache`
`query` PK, `latitude`, `longitude`, `resolved`, `created_at`. Nessun accesso per `anon`/`authenticated`.

## Indici
`shipments_user_created_idx`, `shipments_user_status_idx`, `shipments_tracker_idx`, `shipment_events_shipment_time_idx`, `shipment_events_user_idx`, `shipment_events_shipment_event_uidx`, `notifications_user_created_idx`, `notifications_user_unread_idx`.

## Trigger
- `on_auth_user_created` su `auth.users`: crea il profilo (`handle_new_user`, SECURITY DEFINER).
- `profiles_set_updated_at`, `shipments_set_updated_at`: aggiornano `updated_at`.
- La migrazione crea anche i profili mancanti per utenti già registrati.

## Row Level Security

| Tabella | Policy | Regola |
| --- | --- | --- |
| profiles | select/insert/update own | `auth.uid() = id` |
| shipments | select/update/delete own | `auth.uid() = user_id`; nessun INSERT per il client |
| shipment_events | select own | `auth.uid() = user_id`; scrittura solo backend |
| notifications | select/update/delete own | `auth.uid() = user_id` |
| geocode_cache | nessuna | solo service role |

Privilegi di colonna: `authenticated` può aggiornare solo `shipments.title`, `shipments.is_archived` e `notifications.is_read`.

Realtime: la migrazione aggiunge `shipments` e `notifications` alla pubblicazione `supabase_realtime` se esiste.

## Applicazione
Supabase Dashboard → SQL Editor → incollare il contenuto di `001_initial_schema.sql` → Run. **Non ancora eseguita** al 23/12/2026.

---

## Archivio locale (versione senza login, 23/12/2026)

L'app non usa più Supabase. I dati sono salvati sul dispositivo con AsyncStorage:

| Chiave | Contenuto |
| --- | --- |
| `relaytrack.local.shipments` | Elenco spedizioni (stessi campi principali della tabella `shipments`) |
| `relaytrack.local.events` | Eventi di tutte le spedizioni, senza duplicati (`ship24_event_id` o data+descrizione) |
| `relaytrack.local.notifications` | Notifiche in-app (aggiunta, cambio stato), stato letto/non letto |
| `relaytrack.local.profile` | Nome, località, lingua, notifiche attive |
| `relaytrack.local.apiUrl` | URL backend impostato manualmente (facoltativo) |
| `relaytrack.language`, `relaytrack.onboardingDone` | Preferenze |

Il backend locale tiene in memoria (e in `backend/server/.geocode-cache.json`, escluso da Git) la cache delle geocodifiche.

Le tabelle Supabase descritte sopra non vengono più usate dall'app.
