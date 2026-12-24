# CHANGELOG — RelayTrack

Tutti gli orari sono in ora di Roma (CET).

## [2.0.1] — 24/12/2026 (ora di Roma)

### Aggiunto
- Eliminazione di una singola spedizione dalla Home, dall'elenco Spedizioni e da Live Tracking, con conferma IT/EN. Resta disponibile anche lo svuotamento completo da Profilo.
- Notifiche iOS locali reali (`UNUserNotificationCenter`) e centro notifiche in-app persistente: badge non letti, tap per aprire Live Tracking, segna tutte come lette, svuota. Nessun APNs / account Apple Developer a pagamento.
- Refresh in foreground e `BGAppRefreshTask` per rilevare nuovi stati, eventi, consegne o CAP mancante e registrare solo aggiornamenti reali.

### Aggiunto
- Selettore **Tutti i corrieri** con ricerca locale sull'elenco live `GET /api/couriers`.
- Animazioni spring native per filtri, lista spedizioni, Timeline/Mappa, traduzione e comparsa dei campi CAP/Paese.

### Corretto
- Ripristinato l'aspetto Liquid Glass di Run #7 (vetro interattivo, proporzioni e padding originali) dopo il feedback visivo su iPhone 14.
- Tap al primo tocco mantenuto con correzioni non visive: `.contentShape`, overlay decorativi senza hit testing, e `DragGesture` della tendina limitato alla maniglia.
- Auto-rilevamento: `auto` non viene più inviato a Ship24; il corriere rilevato viene letto da eventi/tracker anche se `courierCode` è una stringa; nome e CAP richiesto si aggiornano dopo il rilevamento.
- Esempio codice tracking accorciato a `MR123456`. Errori di refresh visibili in Home, tastiera richiudibile, parsing date più tollerante.
- Add Shipment mostra e cerca tutti i corrieri live di `GET /api/couriers` (circa 1.641), non solo le chip rapide. Rimosso il campo manuale del codice corriere. Pulsante Traccia pacco distanziato dalla home indicator.
- Auto-rilevamento: polling automatico dopo la creazione del tracker finché Ship24 restituisce corriere ed eventi; il banner CAP/Paese compare appena il corriere rilevato lo richiede.
- CI: XcodeGen 2.49.1 installato dal binario universale ufficiale, senza `brew install` su `macos-26-intel`.

## [2.0.0] — 23/12/2026 (23:15 CET, ora di Roma)

### Aggiunto (App Nativa Swift + SwiftUI iOS 26)
- Nuovo progetto 100% nativo Swift + SwiftUI in `ios-native/` generato tramite XcodeGen (`ios-native/project.yml`), senza toccare `mobile/` né `backend/`.
- **Vero Liquid Glass Apple iOS 26**: `TabView` nativo con barra fluttuante in vetro liquido, `.glassEffect(.regular.interactive(), in: ...)`, `GlassEffectContainer`, `.buttonStyle(.glass)` / `.buttonStyle(.glassProminent)` protetti da `#available(iOS 26.0, *)` con supporto `accessibilityReduceTransparency` e fallback `.ultraThinMaterial` su iOS 18–25.
- **Apple MapKit nativo** in dark mode (`.mapStyle(.standard(elevation: .realistic, emphasis: .muted))`) con percorso `MapPolyline` e pin `Annotation` mostrati esclusivamente quando il backend restituisce coordinate geocodificate reali dagli eventi Ship24.
- **Tendina aggiornamenti richiudibile** stile Apple Maps in Liquid Glass con gesture di trascinamento, molla nativa e pulsante `IT | EN` integrato accanto all'intestazione degli aggiornamenti.
- **Localizzazione completa IT / EN** istantanea in tutta l'app, persistenza locale su file JSON/UserDefaults senza login obbligatorio, icona app 1024×1024 dark/arancione e schermata Impostazioni con test live `GET /health`.
- Aggiornato `.github/workflows/build-unsigned-ipa.yml` per compilare `ios-native/RelayTrack.xcodeproj` con XcodeGen su `macos-latest` e generare `RelayTrack-unsigned.ipa`.

## [1.2.0] — 23/12/2026 (sera, ora di Roma)

### Aggiunto
- `expo-glass-effect@58.0.6` ed `expo-blur@58.0.7` (installati con `npx expo install`, compatibili con Expo SDK 58).
- `mobile/src/components/LiquidGlassSurface.tsx`: Liquid Glass nativo (`GlassView` + `isLiquidGlassAvailable()` / `isGlassEffectAPIAvailable()`, caricati in try/catch) con fallback `BlurView` `systemUltraThinMaterialDark` e bordo traslucido sottile.
- `mobile/src/components/LanguageToggle.tsx`: pulsante IT/EN in vetro che cambia lingua in tutta l’app e salva la scelta.
- Live Tracking: tendina degli aggiornamenti trascinabile e richiudibile (maniglia + freccia, `Animated.spring` su `translateY`, `useNativeDriver`); da chiusa restano visibili circa 112 px + area sicura.
- `.github/workflows/build-unsigned-ipa.yml`: build dell’IPA non firmata su `macos-latest` (avvio manuale o tag `v*`).
- Impostazioni: avviso con istruzioni per l’URL del backend quando l’app gira come IPA installata (`needsManualBackendUrl()` in `src/lib/api.ts`).
- `app.json`: `NSAppTransportSecurity.NSAllowsLocalNetworking` per consentire all’IPA di raggiungere il backend del PC in http sulla rete locale, e descrizione per la rete locale.

### Modificato
- Liquid Glass applicato a: barra di navigazione flottante, pillola profilo e pulsanti in alto della Home (IT/EN, campanella), pulsanti in alto, scheda spedizione e tendina di Live Tracking.
- Badge notifiche spostato fuori dal vetro del pulsante circolare per non essere tagliato.
- Mantenute le versioni verificate per Expo Go SDK 58: `@react-native-async-storage/async-storage@2.2.0`, `react-native-svg@15.16.0`, `AsyncStorage.multiRemove` in `src/lib/storage.ts`.

## 23/12/2026

### 21:40–21:42 — Verifica PC Windows 11
- Comando: elencazione in sola lettura di `C:\Users\Alegr`, Desktop, Documents, Projects, Downloads; ricerca cartelle `*RelayTrack*`; controllo VS Code.
- Risultato: nessuna cartella RelayTrack e nessun `.env` trovato; `C:\Users\Alegr\Projects` esiste (contiene `stambha-work`). VS Code non trovato in `%LOCALAPPDATA%\Programs`. Node v26.15.0, npm 11.21.3, Git 2.56.1.
- Nota: i primi comandi PowerShell con variabili `$` sono falliti perché le variabili venivano rimosse; risolto usando `cmd /c` senza variabili.

### 21:42 — Verifica documentazione Ship24
- Scaricata la specifica OpenAPI ufficiale `https://docs.ship24.com/assets/openapi/ship24-tracking-api.yaml` e lette le pagine trackers, couriers, status, errors, rate-limiter, webhooks.
- Risultato: confermati base URL, endpoint, campi, codici errore, limiti e autenticazione webhook. Confermato che gli eventi hanno `location` solo testuale, senza coordinate.

### 21:43 — Scaffold
- Comando: `npx create-expo-app@latest RelayTrack-scaffold --template default --no-install` (cartella temporanea fuori dal progetto).
- Risultato: versioni corrette per Expo SDK 58.

### 21:44–21:48 — Backend
- Creati `backend/supabase/config.toml`, `backend/supabase/migrations/001_initial_schema.sql`, `backend/supabase/functions/_shared/{cors,supabase,ship24}.ts`, `track-shipment`, `sync-shipments`, `ship24-webhook`, `couriers`, `backend/.env.example`.
- Motivo: backend sicuro che custodisce le chiavi e fa da proxy verso Ship24.
- `deno check`: 0 errori.

### 21:44–21:48 — App mobile
- `npm install` in `mobile/` (623 pacchetti), poi `npx expo install expo-localization`.
- Creati configurazione (`app.json`, `eas.json`, `.env.example`), tema, i18n IT/EN, componenti, contesto, 13 file di schermate, icone generate con Pillow.
- `npx tsc --noEmit`: 1 errore su `BottomTabBarProps.navigation` (API cambiata in Expo Router 58) → corretto con `navigateToTab` → 0 errori.
- `npx expo export --platform ios`: bundle generato correttamente.

### 21:49 — Verifica Ship24
- `GET /couriers`: HTTP 200, 1684 corrieri. Chiave non salvata in alcun file.

### ~21:52 — Documentazione
- Creati README.md, DOCUMENTATION.md, PROGRESS.md, CHANGELOG.md, INSTALLATION.md, API.md, DATABASE.md, SECURITY.md, TESTING.md, ESTIMATE.md e `.gitignore`.

### Dopo le 21:52 — Copia sul PC Windows 11
- Pacchetto `/workspace/RelayTrack.zip` (senza `node_modules`) trasferito in `C:\Users\Alegr\Projects\RelayTrack.zip` ed estratto con `tar -xf RelayTrack.zip` → `C:\Users\Alegr\Projects\RelayTrack`.
- `npm install` in `mobile/`: 625 pacchetti installati.
- `npx tsc --noEmit`: 0 errori su Windows.
- `git init -b main` + `git add -A`: file aggiunti all'indice, nessun commit creato; `node_modules` ignorato.
- Documentazione aggiornata (PROGRESS.md, TESTING.md, CHANGELOG.md) e risincronizzata sul PC.

## 23/12/2026 — Versione senza login (~21:55–22:00 ora di Roma)

Motivo: richiesta dell'utente di togliere il login Supabase e usare la chiave Ship24 tramite un backend locale.

### App mobile
- Rimossi login, registrazione, recupero password e logout dal flusso: splash → onboarding → Home. I file in `src/app/(auth)/` ora reindirizzano alla Home.
- Nuovo `src/lib/storage.ts`: archivio locale AsyncStorage per spedizioni, eventi, notifiche, profilo e URL backend.
- `src/context/AppProviders.tsx` riscritto senza Supabase Auth.
- `src/lib/api.ts` riscritto per il backend locale, con scoperta automatica dell'IP del PC da `Constants.expoConfig.hostUri` (porta 8787), `EXPO_PUBLIC_API_URL` o URL salvato in Impostazioni.
- Nuovo `src/lib/sync.ts` per aggiornare le spedizioni.
- Aggiornate Home, Consegnate, Profilo (nome e località locali), Notifiche, Aggiungi spedizione (duplicati controllati in locale), Live Tracking (lettura/eliminazione locale), Impostazioni (stato backend, URL manuale, cancella dati locali).
- Rimosso `src/lib/supabase.ts` e le dipendenze `@supabase/supabase-js`, `expo-secure-store`, `react-native-url-polyfill`; rimosso il plugin `expo-secure-store` da `app.json`.
- Traduzioni IT/EN aggiornate.

### Backend locale
- Creati `backend/server/index.mjs`, `backend/server/package.json`, `backend/server/.env.example`.
- `.gitignore`: aggiunto `backend/server/.geocode-cache.json`.

### Avvio
- Creato `start-relaytrack.ps1`.
- `mobile/.env.example` aggiornato: nessuna configurazione Supabase richiesta.

### Windows
- Aggiornamento estratto in `C:\Users\Alegr\Projects\RelayTrack`.
- Vecchio `mobile/src/lib/supabase.ts` spostato in `C:\Users\Alegr\Projects\RelayTrack-backup-removed\` (non eliminato).
- `backend/server/.env` creato con la chiave Ship24 (valore non riportato).
- Test backend superati; server di prova arrestato.

### Documentazione
- Aggiornati README, INSTALLATION, DOCUMENTATION, API, DATABASE, SECURITY, PROGRESS, TESTING, CHANGELOG.
