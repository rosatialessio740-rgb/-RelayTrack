# TESTING — RelayTrack

Sono riportati solo test realmente eseguiti.

## Test eseguiti sul box di sviluppo (23/12/2026)

| Ora (CET) | Test | Comando | Esito |
| --- | --- | --- | --- |
| ~21:45 | Installazione dipendenze mobile | `npm install` in `mobile/` | OK, 623 pacchetti |
| ~21:47 | Controllo tipi app | `npx tsc --noEmit` | Prima esecuzione: 1 errore (`BottomTabBarProps` senza `navigation` in Expo Router 58). Corretto usando `navigateToTab`. Seconda esecuzione: **0 errori** |
| ~21:48 | Bundle iOS | `npx expo export --platform ios` | OK, bundle Hermes iOS generato (5.6 MB) |
| ~21:48 | Controllo tipi Edge Functions | `deno check` su track-shipment, sync-shipments, ship24-webhook, couriers | **0 errori** |
| 21:49 | Validità chiave Ship24 | `GET https://api.ship24.com/public/v1/couriers` (chiave solo in variabile temporanea) | **HTTP 200**, 1684 corrieri; `ratelimit-limit: 1`. Nessun tracking eseguito |
| ~21:50 | Ricerca segreti nei file | `grep` di pattern `apik_…` / `sb_secret_…` | Nessuna chiave trovata |

Una prima chiamata `GET /couriers` è partita senza chiave (input interattivo vuoto) e ha risposto HTTP 401 `auth_invalid_api_key`: non è un problema della chiave, che nella chiamata successiva ha risposto 200.

## Test eseguiti sul PC Windows 11

| Test | Comando | Esito |
| --- | --- | --- |
| Estrazione | `tar -xf RelayTrack.zip` in `C:\Users\Alegr\Projects` | OK, struttura completa |
| Dipendenze | `npm install` in `mobile/` | OK, 625 pacchetti; `npm audit`: 7 vulnerabilità (5 moderate, 2 high) nelle dipendenze, non corrette per evitare aggiornamenti incompatibili |
| Controllo tipi | `npx tsc --noEmit` in `mobile/` | **0 errori** |
| Git | `git init -b main`, `git add -A` | OK; `mobile/node_modules/` risulta ignorato; nessun file `.env` presente |

## Non ancora testato
- Applicazione della migrazione SQL su Supabase.
- Deploy e invocazione delle Edge Functions.
- Registrazione, login, recupero password reali.
- Aggiunta di una spedizione con tracking Ship24 reale.
- Visualizzazione su iPhone 14 in Expo Go.
- RLS con due utenti diversi.

## Checklist test iPhone 14 (Expo Go)
1. Avvio: splash animata → onboarding (solo la prima volta) → login.
2. Registrazione nuovo account; conferma email se richiesta; login.
3. Recupero password: arriva l'email.
4. Home: header con nome, campanella, hero, ricerca, filtri, barra inferiore come nel riferimento.
5. Aggiungi spedizione con un codice reale: corriere rilevato, eventi reali.
6. Scanner: permesso fotocamera, lettura codice a barre/QR.
7. Live Tracking: timeline reale; mappa con punti solo se le località sono state geocodificate, altrimenti avviso.
8. Pull-to-refresh aggiorna senza duplicare eventi.
9. Filtri e ricerca.
10. Consegnate.
11. Notifiche: nuova notifica dopo aggiunta/cambio stato, segna tutte lette.
12. Profilo: modifica nome/località, riavvio app, dati mantenuti.
13. Impostazioni: cambio IT/EN immediato su tutte le schermate; verifica connessioni.
14. Logout e nuovo login.
15. Secondo account: non vede le spedizioni del primo.

---

## Versione senza login — test eseguiti il 23/12/2026 (~21:55–22:00 ora di Roma)

| Dove | Test | Esito |
| --- | --- | --- |
| Box | `npx tsc --noEmit` in `mobile/` | **0 errori** |
| Box | `npx expo export --platform ios` | OK, bundle iOS generato |
| Box | Backend locale: `GET /health` | `{"ok":true,"ship24Configured":true,"geocoding":true}` |
| Box | Backend locale: `GET /api/couriers` | HTTP 200, 1641 corrieri (esclusi i deprecati) |
| Box | `POST /api/track` con codice non valido | HTTP 400 `invalid_tracking_number` (nessuna chiamata a Ship24) |
| Box | `OPTIONS` preflight | 204 con header CORS |
| Windows | Estrazione aggiornamento, `npm install` in `mobile/` | OK (11 pacchetti Supabase rimossi) |
| Windows | `npx tsc --noEmit` | Prima esecuzione: errori nel vecchio `mobile/src/lib/supabase.ts` rimasto dalla versione precedente (estraendo lo zip i file vecchi non vengono rimossi). Spostato in `C:\Users\Alegr\Projects\RelayTrack-backup-removed\mobile-src-lib-supabase.ts`. Seconda esecuzione: **0 errori** |
| Windows | `npx expo export --platform ios` | OK |
| Windows | `backend/server/.env` | Creato con la chiave; `git check-ignore` → ignorato dalla regola `**/.env` |
| Windows | Backend locale avviato sulla porta 8787: `GET /health` | `{"ok":true,"ship24Configured":true,"geocoding":true}` |
| Windows | `GET /api/couriers` | HTTP 200, 1641 corrieri |
| Windows | `POST /api/track` con codice non valido | HTTP 400 |
| Windows | Arresto del server di prova | Processo terminato, porta 8787 libera |
| Windows | `git status --ignored` | `!! backend/server/.env` (ignorato); solo i `.env.example` sono tracciati |
| Windows | Ricerca chiavi nei file tracciati (`git grep --cached`) | 0 corrispondenze |
| Windows | Parsing di `start-relaytrack.ps1` | 0 errori |

Non ancora testato: tracking reale di una spedizione tramite `POST /api/track` / `GET /api/track/:trackerId`, geocodifica reale, apertura su iPhone 14 con Expo Go, raggiungibilità del backend dall'iPhone in Wi‑Fi, esecuzione completa di `start-relaytrack.ps1`.

### Checklist iPhone 14 aggiornata
1. Eseguire `start-relaytrack.ps1`, consentire Node.js nel firewall (reti private).
2. Scansionare il QR con Expo Go: splash → onboarding → Home, senza login.
3. Impostazioni → Verifica connessioni: "Connesso".
4. Aggiungere una spedizione con un codice reale: corriere, stato ed eventi reali.
5. Live Tracking, pull-to-refresh, filtri, ricerca, scanner, consegnate, notifiche.
6. Profilo: nome e località visibili nella Home dopo il riavvio.
7. Cambio lingua IT/EN.
8. Chiudere e riaprire l'app: dati ancora presenti.

## v1.2 — prove su iPhone 14 (Expo Go, SDK 58)

1. Avvia `start-relaytrack.ps1`, apri Expo Go e ricarica l’app.
2. **Home**: pillola profilo, pulsante IT/EN e campanella in alto devono apparire in vetro traslucido; tocca IT/EN → tutta l’app cambia lingua; chiudi e riapri l’app → la lingua resta.
3. **Barra in basso**: la pillola di navigazione deve essere in vetro.
4. **Live Tracking**: pulsanti in alto, scheda spedizione e tendina in vetro.
5. Trascina la maniglia della tendina verso il basso → scende lasciando maniglia + corriere/stato + IT/EN + freccia; la mappa è libera. Trascina verso l’alto, tocca la maniglia o la freccia → risale.
6. Tocca IT/EN nella tendina → cambia lingua.

## v1.2 — IPA non firmata

1. Esegui il workflow **Build unsigned IPA** su GitHub Actions (vedi INSTALLATION.md).
2. Scarica l’artifact, firma con il tuo signer e installa.
3. Nell’app: **Impostazioni → Connessioni** → inserisci `http://<IP del PC>:8787` → **Salva** → **Verifica connessione**. iPhone e PC devono essere sulla stessa Wi‑Fi e il backend avviato.

### v1.2 — verifiche eseguite il 23/12/2026 (~22:28–22:35 ora di Roma)

| Verifica | Box di sviluppo | PC Windows 11 |
| --- | --- | --- |
| `npx expo install expo-glass-effect expo-blur` | OK (`expo-glass-effect@58.0.6`, `expo-blur@58.0.7`) | OK (stesse versioni) |
| `npx expo install --check` | "Dependencies are up to date" (0 differenze) | "Dependencies are up to date" (0 differenze) |
| `npx tsc --noEmit` | 0 errori | 0 errori |
| `npx expo export --platform ios` | OK (bundle 4.8 MB) | OK (bundle 4.8 MB, stesso hash del bundle del box) |
| async-storage 2.2.0 / react-native-svg 15.16.0 / `multiRemove` | invariati | invariati |
| `backend/server/.env` | — | presente, non modificato (23/12 21:58), escluso da Git |
| `start-relaytrack.ps1` con rilevamento IP LAN | — | non modificato (23/12 22:07) |

Backup prima dell'aggiornamento: `C:\Users\Alegr\Projects\RelayTrack-backup-before-v12`.
Non ancora provato: resa del Liquid Glass e della tendina su iPhone, esecuzione del workflow IPA su GitHub Actions.
