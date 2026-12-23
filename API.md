# API — RelayTrack

## 1. Ship24 Tracking API v1 (verificata il 23/12/2026)

Fonti ufficiali consultate:
- Specifica OpenAPI 3.1: https://docs.ship24.com/assets/openapi/ship24-tracking-api.yaml
- https://docs.ship24.com/getting-started, /trackers, /couriers, /status/, /errors, /rate-limiter
- https://docs.ship24.com/webhooks/specification, /webhooks/authentication

- **Base URL:** `https://api.ship24.com/public/v1`
- **Autenticazione:** header `Authorization: Bearer <SHIP24_API_KEY>` (solo backend).

### Endpoint usati

| Endpoint | Uso in RelayTrack | Note dalla documentazione |
| --- | --- | --- |
| `POST /trackers/track` | `track-shipment` (aggiunta) e `sync-shipments` se manca il tracker | Crea il tracker se non esiste e restituisce i risultati. Idempotente con lo stesso payload. La prima chiamata può richiedere fino a 1 minuto. Viene rifiutato quando la quota è esaurita. Risposta `201` con `data.trackings[]`. |
| `GET /trackers/:trackerId/results` | `sync-shipments` | Risultati di un tracker esistente; `data.trackings[]` con un solo elemento. `404 tracker_not_found`. Non crea tracker. |
| `GET /couriers` | `couriers` | Elenco corrieri: `data.couriers[]` con `courierCode`, `courierName`, `website`, `isPost`, `countryCode`, `requiredFields`, `isDeprecated`. Limite 1 richiesta/secondo. |

### Corpo di `POST /trackers/track`

Campi documentati: `trackingNumber` (obbligatorio), `shipmentReference`, `clientTrackerId`, `originCountryCode`, `destinationCountryCode`, `destinationPostCode`, `shippingDate`, `courierCode` (max 3), `courierName`, `trackingUrl`, `orderNumber`, `settings.restrictTrackingToCourierCode`.

RelayTrack invia `trackingNumber`, `clientTrackerId` e `shipmentReference` uguali all'id della spedizione, e facoltativamente `courierCode`, `destinationCountryCode`, `destinationPostCode`, `originCountryCode`.

### Struttura dei risultati

Ogni elemento di `data.trackings[]` contiene:
- `tracker`: `trackerId`, `trackingNumber`, `shipmentReference`, `clientTrackerId`, `courierCode`, `isSubscribed`, `isTracked`, `createdAt`.
- `shipment`: `shipmentId`, `statusCode`, `statusCategory`, `statusMilestone`, `originCountryCode`, `destinationCountryCode`, `delivery`, ...
- `events[]`: `eventId`, `status` (testo del corriere), `occurrenceDatetime`, `order`, `location` (**testo**, nessuna coordinata), `courierCode`, `statusCode`, `statusCategory`, `statusMilestone`.
- `statistics.timestamps`.

La specifica OpenAPI **non contiene campi di latitudine/longitudine**: Ship24 non fornisce posizioni GPS.

### Webhook

- Ship24 invia `POST` all'URL configurato nella dashboard con corpo `{ "trackings": [ { metadata, tracker, shipment, events, statistics } ] }`.
- Header `Authorization: Bearer <Webhook Secret>`; il backend lo confronta con `SHIP24_WEBHOOK_SECRET`.
- L'endpoint deve rispondere 2xx entro 15 secondi, altrimenti Ship24 ritenta.

### Limiti di frequenza (finestra di 1 secondo)

| Endpoint | req/s |
| --- | --- |
| `POST /trackers/track` | 10 |
| `GET /trackers/:trackerId/results` | 10 |
| `GET /couriers` | 1 |

Header: `RateLimit-Limit`, `RateLimit-Remaining`, `RateLimit-Reset` (secondi) e `X-RateLimit-*`. Il backend attende se `RateLimit-Remaining` è 0 e su `429` ritenta con backoff esponenziale (max 3 tentativi), rispettando `Retry-After`.

### Errori gestiti

| HTTP | Significato | Gestione |
| --- | --- | --- |
| 400 | richiesta non valida | errore restituito all'app |
| 401 | chiave API non valida | 502 all'app con codice `auth_invalid_api_key` |
| 403 | `quota_limit_reached` | messaggio "quota esaurita" |
| 404 | `tracker_not_found` | errore registrato nel riepilogo sync |
| 409 | `request_conflict` | ritentativo |
| 422 | `no_active_subscription` | errore restituito |
| 429 | troppe richieste | backoff, poi errore `rate_limited` |
| 5xx / timeout / rete | errore Ship24 o rete | ritentativo, poi errore |

Formato errore Ship24: `{ "errors": [ { "code", "message" } ], "data": null }`.

### Verifica reale della chiave (23/12/2026 21:49 CET)

`GET /couriers` con la chiave del proprietario: **HTTP 200**, **1684 corrieri**. Presenti tra gli altri: `mondialrelay` (Mondial Relay), `it-post` (Poste italiane), `dhl`, `ups`, `fedex`, `gls`, `gls-it`, `brt-it` (BRT Italy), `amazon`, `amazon-it`. Header: `ratelimit-limit: 1`, `ratelimit-remaining: 0`, `ratelimit-reset: 1`. Nessuna chiamata di tracking effettuata (nessuna quota spedizioni consumata).

## 2. API del backend (Supabase Edge Functions)

Base: `https://<project-ref>.supabase.co/functions/v1/`
Header: `Authorization: Bearer <JWT utente>`, `apikey: <chiave pubblica>`, `Content-Type: application/json`.

### `POST track-shipment`
Body: `{ trackingNumber, title?, courierCode?, destinationCountryCode?, destinationPostCode?, originCountryCode? }`
- `201` `{ shipment, newEvents }`
- `400 invalid_tracking_number`, `401 unauthorized`, `409 already_exists` (+ `shipmentId`), errori Ship24 mappati.

### `POST sync-shipments`
Body: `{ shipmentId?, force? }`
- Senza `shipmentId`: aggiorna fino a 15 spedizioni attive non consegnate, saltando quelle sincronizzate negli ultimi 10 minuti.
- Con `shipmentId`: aggiorna quella spedizione (intervallo minimo 60 s salvo `force`).
- `200` `{ synced, skipped, changed, newEvents, errors[] }`. Si ferma su 401/403/429 di Ship24.

### `GET couriers`
- `200` `{ couriers: [...] }` (esclusi i deprecati), cache in memoria 12 ore.

### `POST ship24-webhook`
- Header `Authorization: Bearer <SHIP24_WEBHOOK_SECRET>`.
- `200` `{ received, updated }`, `401` se il segreto non corrisponde, `503` se non configurato.

## 3. Geocodifica (facoltativa)

OpenStreetMap Nominatim `GET https://nominatim.openstreetmap.org/search?q=<location>&format=jsonv2&limit=1`, con `User-Agent` identificativo e al massimo ~1 richiesta/secondo. Solo per testi `location` realmente restituiti da Ship24; risultati in cache in `geocode_cache`. Se fallisce, `latitude`/`longitude` restano `null`. Disattivabile con `GEOCODING_ENABLED=false`.

## 4. Expo Push

`POST https://exp.host/--/api/v2/push/send` con il token Expo salvato nel profilo, solo se `push_enabled` è attivo.

---

## Backend locale Node.js (`backend/server/index.mjs`, dal 23/12/2026)

Ascolta su `0.0.0.0:8787` (configurabile con `PORT`/`HOST`), CORS aperto. Legge `SHIP24_API_KEY` da `backend/server/.env`.

| Endpoint | Descrizione |
| --- | --- |
| `GET /health` | `{ ok: true, ship24Configured: boolean, geocoding: boolean }` |
| `GET /api/couriers` | Proxy di Ship24 `GET /couriers`, cache 12 ore, esclusi i deprecati |
| `POST /api/track` | Body `{ trackingNumber, courierCode?, destinationCountryCode?, destinationPostCode?, originCountryCode? }`; proxy di Ship24 `POST /trackers/track` |
| `GET /api/track/:trackerId` | Proxy di Ship24 `GET /trackers/:trackerId/results` (aggiornamenti) |

Risposta normalizzata di `/api/track` e `/api/track/:trackerId`:
```json
{
  "trackerId": "...",
  "trackingNumber": "...",
  "courierCode": "...",
  "courierName": "...",
  "statusMilestone": "in_transit",
  "statusCategory": "pending",
  "originLocation": "IT",
  "destinationLocation": "IT",
  "latestLocation": "...",
  "lastEventAt": "...",
  "events": [{ "ship24_event_id": "...", "status_milestone": "...", "status_description": "...", "location": "...", "occurred_at": "...", "courier_code": "...", "latitude": null, "longitude": null }],
  "syncedAt": "..."
}
```
Eventi ordinati dal più recente. `latitude`/`longitude` solo se la geocodifica della località reale riesce, altrimenti `null`.

Errori: `400 invalid_tracking_number`, `404 tracker_not_found`, `503 ship24_key_missing`, `502 auth_invalid_api_key`, `403 quota_limit_reached`, `429 rate_limited`, `504 ship24_timeout`. Gestione di `RateLimit-*`, `429` e 5xx con backoff (max 3 tentativi) come descritto sopra.

Le Edge Functions Supabase descritte sopra non sono più usate dall'app.
