# PROGRESS — RelayTrack

Aggiornato: 23/12/2026 (ora di Roma).

| Fase | Descrizione | Stato |
| --- | --- | --- |
| 1 | Analisi PC e strumenti | Completata: nessuna cartella RelayTrack esistente; Node v26.15.0, npm 11.21.3, Git 2.56.1; VS Code non presente in `%LOCALAPPDATA%\Programs` |
| 2 | Ambiente Windows | Completata: progetto estratto in `C:\Users\Alegr\Projects\RelayTrack`, `npm install` e `npx tsc --noEmit` eseguiti su Windows con esito positivo, repository Git inizializzato |
| 3 | Progetto Expo | Completata: Expo SDK 58, TypeScript strict, Expo Router |
| 4 | Design | Completata: design system scuro/arancione dal riferimento |
| 5 | Schermate | Completata nel codice: 18 funzionalità |
| 6 | Database e autenticazione | Codice pronto (migrazione SQL, RLS, Auth nel client). **Migrazione non ancora applicata** al progetto Supabase |
| 7 | Integrazione corrieri | Codice pronto (4 Edge Functions). Chiave Ship24 verificata con `GET /couriers` (HTTP 200). **Funzioni non ancora pubblicate**; tracking reale end-to-end non ancora provato |
| 8 | Notifiche | Centro notifiche in-app e registrazione token push predisposti; push remote iOS richiedono Apple Developer |
| 9 | Test su iPhone con Expo Go | **Non ancora eseguito** (richiede configurazione Supabase pubblica e backend pubblicato) |
| 10 | Build iOS | `eas.json` pronto; build non eseguita (richiede account Expo e Apple Developer) |
| 11 | Documentazione | 10 file creati |

## Copia su Windows 11

- Progetto copiato ed estratto in `C:\Users\Alegr\Projects\RelayTrack` (archivio `C:\Users\Alegr\Projects\RelayTrack.zip` lasciato accanto, non eliminato).
- `mobile/.env` non presente: mancano URL e chiave pubblica Supabase.

---

## Versione senza login — 23/12/2026, ~21:55–22:00 (ora di Roma)

Richiesta dell'utente: togliere il login Supabase, lasciare l'app senza login e usare la chiave API Ship24.

| Attività | Stato |
| --- | --- |
| Rimozione del login e del requisito Supabase nell'app | Completata: splash → onboarding → Home; vecchie schermate auth reindirizzano alla Home |
| Archivio locale (spedizioni, eventi, notifiche, profilo, lingua) con AsyncStorage | Completato |
| Backend locale Node.js `backend/server/index.mjs` | Completato e provato su box e Windows |
| Scoperta automatica del backend dall'IP di Expo + override in Impostazioni | Completata |
| Launcher `start-relaytrack.ps1` | Creato; sintassi verificata (0 errori di parsing), **non ancora eseguito per intero** perché avvia Expo in modalità interattiva |
| `backend/server/.env` con la chiave Ship24 sul PC | Creato, verificato escluso da Git |
| `backend/supabase/` | Non modificato |
| Test su iPhone 14 con Expo Go | **Non ancora eseguito** |
| Tracking reale di una spedizione (`POST /api/track`) | **Non ancora eseguito** (consumerebbe quota Ship24) |

## v1.2 — Liquid Glass, tendina richiudibile, pulsante IT/EN, IPA non firmata (23/12/2026, sera, ora di Roma)

| Attività | Stato |
| --- | --- |
| Liquid Glass nativo con fallback blur (`LiquidGlassSurface`) | Completato |
| Tendina aggiornamenti trascinabile/richiudibile in Live Tracking | Completata |
| Pulsante IT/EN in Home e nella tendina | Completato |
| Workflow IPA non firmata | Creato, **non ancora eseguito su GitHub** |
| Avviso URL backend per IPA in Impostazioni | Completato |
| Verifica su Windows 11 | vedi TESTING.md |
| 10 | App nativa Swift + SwiftUI iOS 26 (`ios-native/`) | Creata con Liquid Glass nativo (`.glassEffect`, `GlassEffectContainer`, `TabView`), Apple MapKit dark mode, tendina aggiornamenti richiudibile + toggle `IT | EN`, XcodeGen e workflow CI aggiornato |
| 11 | Fix iPhone 14 / iOS 27 + notifiche locali | Eliminazione singola spedizione, tap al primo tocco, notifiche iOS locali + centro notifiche in-app (senza APNs) |
