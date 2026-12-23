# DOCUMENTATION — RelayTrack

## 1. Architettura

```
 iPhone (Expo Go / build EAS)
   │  Supabase Auth (email + password), query con chiave PUBBLICA + JWT utente (RLS)
   │  chiamate HTTPS alle Edge Functions con il JWT utente
   ▼
 Supabase
   ├─ Auth
   ├─ PostgreSQL + Row Level Security (profiles, shipments, shipment_events, notifications, geocode_cache)
   └─ Edge Functions (Deno)  ── SHIP24_API_KEY, SUPABASE_SECRET_KEY (solo server)
         │
         ├─► Ship24 Tracking API v1  (https://api.ship24.com/public/v1)
         └─► OpenStreetMap Nominatim (geocodifica facoltativa di località testuali reali)
 Ship24 ──webhook──► Edge Function ship24-webhook (verifica SHIP24_WEBHOOK_SECRET)
```

- **Frontend** (`mobile/`): React Native 0.88, Expo SDK 58, TypeScript strict, Expo Router. Usa solo `EXPO_PUBLIC_SUPABASE_URL` e `EXPO_PUBLIC_SUPABASE_PUBLISHABLE_KEY`.
- **Backend** (`backend/`): migrazione SQL e 4 Edge Functions. Le chiavi segrete esistono solo come secrets delle funzioni.
- Il client **legge** direttamente le proprie righe tramite RLS; **scrive** spedizioni ed eventi solo tramite le Edge Functions, che sono le uniche a parlare con Ship24.

## 2. Design (dal riferimento allegato)

| Elemento | Implementazione |
| --- | --- |
| Sfondo | `#0E0E10` (`src/theme/colors.ts`) |
| Card | `#1C1C1E` / `#242428`, raggio 20–24 |
| Accento | arancione `#FF6B2C` → `#FF8547` (gradiente hero) |
| Testo secondario | `#8E8E93` |
| Tipografia | font di sistema (SF Pro su iOS) |
| Icone | Ionicons outline + icone pacco SVG isometriche (`PackageIllustration.tsx`) |

### Home (`(tabs)/index.tsx`)
- Pillola scura in alto: avatar circolare (immagine o iniziali), "Ciao {nome}", località del profilo se impostata; a destra pulsante circolare notifiche con badge dei non letti.
- "Spedizione in corso": carosello orizzontale di hero card arancioni (titolo, stato sulla seconda riga, pillola chiara con il codice in arancione, freccia in cerchio bianco in alto a destra, illustrazione pacchi isometrica in basso a destra), puntini del carosello sotto.
- "Spedizioni recenti" + "Vedi tutte".
- Barra di ricerca a pillola scura con lente e pulsante scanner.
- Filtri a pillola: Tutte (attiva arancione), In attesa, In consegna, Consegnate.
- Card spedizione: icona pacco in cerchio scuro, titolo, ID, chevron.
- Barra inferiore flottante a pillola: Home (pillola arancione se attiva), Consegnate, Aggiungi, Profilo.

### Live Tracking (`tracking/[id].tsx`)
- Mappa a tutto schermo in tema scuro (`userInterfaceStyle="dark"` su Apple Maps iOS, `customMapStyle` scuro per Google Maps).
- Header trasparente: cerchio indietro, titolo "Live Tracking", cerchio scanner.
- Card scura flottante con icona pacco, titolo, ID e badge di stato.
- Percorso arancione e marker (origine = pin, tappe intermedie, posizione più recente = marker arancione con pacco) **solo** per eventi che hanno coordinate ricavate da località reali. Se non ci sono punti, banner "Posizione sulla mappa non disponibile".
- Bottom sheet scuro: corriere (nome reale rilevato da Ship24 o codice), aggiorna, elimina; origine/destinazione (codici paese rilevati), ultimo aggiornamento; "Stato corriere" con timeline verticale tratteggiata arancione, nodo attivo luminoso, stato, descrizione, località e data a destra; "Mostra tutta la cronologia".

## 3. Schermate e funzionalità

| # | Funzionalità | File | Note |
| --- | --- | --- | --- |
| 1 | Splash | `app/index.tsx` | animazione logo, attende ripristino sessione e preferenze |
| 2 | Onboarding | `app/onboarding.tsx` | 3 slide, saltabile, memorizzato in AsyncStorage |
| 3 | Registrazione | `app/(auth)/register.tsx` | `supabase.auth.signUp` con nome e lingua |
| 4 | Login | `app/(auth)/login.tsx` | `supabase.auth.signInWithPassword` |
| 5 | Recupero password | `app/(auth)/forgot-password.tsx` | `resetPasswordForEmail` |
| 6 | Home | `app/(tabs)/index.tsx` | vedi sopra |
| 7 | Aggiunta spedizione | `app/add-shipment.tsx`, `app/scanner.tsx` | codice manuale o scanner (expo-camera), nome, corriere facoltativo, paese/CAP facoltativi |
| 8 | Tracking automatico | Home (focus), Live Tracking (focus), pull-to-refresh | chiama `sync-shipments`; il backend limita la frequenza |
| 9 | Rilevamento corriere | backend `applyTracking` | codice corriere dagli eventi Ship24, nome da `GET /couriers` |
| 10 | Live Tracking | `app/tracking/[id].tsx` | vedi sopra |
| 11 | Cronologia eventi | Live Tracking | timeline completa espandibile |
| 12 | Notifiche | `app/notifications.tsx` | tabella `notifications`, segna tutte lette, tap apre la spedizione |
| 13 | Ricerca | Home, Consegnate | per codice, nome, corriere |
| 14 | Filtri | Home | Tutte / In attesa / In consegna / Consegnate |
| 15 | Consegnate | `app/(tabs)/delivered.tsx` | |
| 16 | Profilo | `app/(tabs)/profile.tsx` | nome e località salvati in `profiles`, statistiche, logout |
| 17 | Impostazioni | `app/settings.tsx` | notifiche on/off, lingua, stato connessioni, sicurezza |
| 18 | Lingua IT/EN | `src/i18n/*` | cambio immediato, salvato in AsyncStorage e nel profilo |

## 4. Flussi principali

**Aggiunta spedizione**: app → `track-shipment` (JWT) → controllo duplicato → inserimento riga → Ship24 `POST /trackers/track` (con `clientTrackerId` = id spedizione) → salvataggio tracker, corriere, stato, eventi (con geocodifica facoltativa) → notifica "Spedizione aggiunta". Se Ship24 rifiuta, la riga appena creata viene rimossa.

**Aggiornamento**: app → `sync-shipments` → per ogni spedizione attiva non sincronizzata negli ultimi 10 minuti → Ship24 `GET /trackers/:trackerId/results` → inserimento dei soli eventi nuovi → notifica se cambia `status_milestone` → eventuale push Expo.

**Webhook**: Ship24 → `ship24-webhook` (Authorization: Bearer <webhook secret>) → trova le spedizioni per `ship24_tracker_id` o `clientTrackerId` → stesso aggiornamento.

## 5. Mappatura stati

| Ship24 `statusMilestone` | Categoria app |
| --- | --- |
| `pending`, `info_received`, `in_transit` | `pending` ("In attesa") |
| `out_for_delivery`, `available_for_pickup`, `failed_attempt` | `on_delivery` ("In consegna") |
| `delivered` | `delivered` |
| `exception` | `exception` |

## 6. Limiti noti

- Ship24 non fornisce coordinate GPS: la mappa dipende dalla geocodifica del testo della località, che può essere imprecisa o non risolta.
- Le notifiche push remote su iOS richiedono una build con credenziali APNs (Apple Developer Program). In Expo Go restano disponibili il centro notifiche in-app e il permesso notifiche; la registrazione del token push viene saltata se non c'è un `projectId` EAS.
- La build iOS installabile fuori da Expo Go e la pubblicazione su App Store richiedono Apple Developer Program.

---

## 7. Versione senza login (23/12/2026)

### Architettura
```
 iPhone (Expo Go)
   │  HTTP sulla rete Wi-Fi locale
   ▼
 Backend locale Node.js sul PC (backend/server/index.mjs, porta 8787)
   │  SHIP24_API_KEY letta da backend/server/.env
   ├─► Ship24 Tracking API v1
   └─► OpenStreetMap Nominatim (solo località reali)

 Dati salvati sul dispositivo: AsyncStorage (src/lib/storage.ts)
```

### Flusso di avvio
Splash animata → onboarding (solo la prima volta, saltabile) → Home. Le vecchie rotte `/(auth)/login`, `/register`, `/forgot-password` reindirizzano alla Home.

### Scoperta del backend
`src/lib/api.ts` usa, in ordine: URL salvato in Impostazioni → `EXPO_PUBLIC_API_URL` → IP ricavato da `Constants.expoConfig.hostUri` (porta 8787) → `http://localhost:8787`.

### Schermate aggiornate
- **Profilo**: nome e località salvati in locale, statistiche, accesso a Impostazioni. Rimosso il logout.
- **Impostazioni**: notifiche in-app on/off, lingua IT/EN, stato del backend locale (con indicazione se manca la chiave Ship24), URL backend manuale, sicurezza, rivedi introduzione, **cancella dati locali** con conferma.
- **Notifiche**: salvate in locale quando si aggiunge una spedizione o cambia lo stato.

### Dipendenze rimosse dall'app
`@supabase/supabase-js`, `expo-secure-store`, `react-native-url-polyfill`.
