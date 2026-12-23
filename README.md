# RelayTrack

RelayTrack è un'app iPhone per seguire le spedizioni: aggiungi un codice di tracking, il **backend locale** sul PC interroga **Ship24**, e l'app salva spedizioni, cronologia reale degli eventi, notifiche e profilo **sul dispositivo**. Nessun login e nessun account. Interfaccia scura con accento arancione, fedele all'immagine di riferimento, in italiano e inglese.

> Aggiornamento del 23/12/2026: su richiesta dell'utente il login Supabase è stato rimosso. L'app ora funziona senza account e usa un piccolo backend Node.js locale che custodisce la chiave Ship24. La precedente integrazione Supabase resta in `backend/supabase/` (non modificata, non usata dall'app).

## Avvio rapido su Windows 11 (un solo comando)

```powershell
cd C:\Users\Alegr\Projects\RelayTrack
powershell -ExecutionPolicy Bypass -File .\start-relaytrack.ps1
```

Lo script avvia il backend locale Ship24 (porta 8787) in una finestra separata e poi `npx expo start`. Inquadra il QR code con la fotocamera dell'iPhone 14 (app **Expo Go**, stessa rete Wi‑Fi del PC).

La chiave Ship24 si trova solo in `backend/server/.env` (escluso da Git).

## IPA non firmata per il tuo signer (GitHub Actions)

Se hai un tuo signer per iPhone (Sideloadly, AltStore, Feather, ESign, ...) ti serve solo il file
`RelayTrack-unsigned.ipa`. GitHub lo crea gratis su un Mac in cloud con il workflow
`.github/workflows/build-unsigned-ipa.yml`.

1. Crea un repository su GitHub (può essere pubblico) e carica il progetto **senza** `node_modules`, `.expo` e soprattutto **senza** `backend/server/.env` (la chiave Ship24 non deve finire su GitHub; `.gitignore` la esclude già).
2. Su GitHub apri la scheda **Actions** e abilita i workflow se richiesto.
3. Scegli **Build unsigned IPA** → **Run workflow** → **Run workflow** (oppure crea un tag `v1.0.0`).
4. Attendi la fine (di solito 10–20 minuti).
5. Apri l'esecuzione completata e, in fondo, in **Artifacts**, scarica **RelayTrack-unsigned-ipa**. Estrai lo zip: contiene `RelayTrack-unsigned.ipa`.
6. Firma e installa l'IPA con il tuo signer sull'iPhone.

**Backend con l'IPA installata:** fuori da Expo Go l'app non può ricavare da sola l'IP del PC.
Apri **Impostazioni → Connessioni → URL backend** e inserisci l'indirizzo del PC sulla rete locale,
es. `http://192.168.0.214:8787` (iPhone e PC sulla stessa Wi‑Fi, backend avviato), oppure l'URL https di un backend online. Poi tocca **Salva**.

## Struttura

```
RelayTrack/
├─ start-relaytrack.ps1     # avvio unico: backend locale + Expo
├─ README.md, DOCUMENTATION.md, PROGRESS.md, CHANGELOG.md, INSTALLATION.md
├─ API.md, DATABASE.md, SECURITY.md, TESTING.md, ESTIMATE.md
├─ mobile/                  # App React Native + Expo + TypeScript (Expo Router)
│  └─ src/
│     ├─ app/               # Splash, onboarding, Home, Consegnate, Profilo, Aggiungi, Scanner,
│     │                     # Live Tracking, Notifiche, Impostazioni (le vecchie schermate auth reindirizzano alla Home)
│     ├─ components/        # Componenti UI del design system
│     ├─ context/           # Profilo locale, lingua, onboarding
│     ├─ i18n/              # Traduzioni IT/EN
│     ├─ lib/               # storage.ts (AsyncStorage), api.ts (backend locale), sync.ts
│     └─ theme/
└─ backend/
   ├─ server/               # Backend locale Node.js (nessuna dipendenza esterna)
   │  ├─ index.mjs
   │  ├─ .env.example       # .env reale solo sul PC, escluso da Git
   │  └─ package.json
   └─ supabase/             # Versione precedente con Supabase (non usata, non modificata)
```

## Come funziona

1. L'app si apre: splash → onboarding (solo la prima volta) → Home.
2. L'app trova il backend locale usando l'IP del PC da cui Expo serve l'app, porta 8787 (modificabile in Impostazioni o con `EXPO_PUBLIC_API_URL`).
3. Quando aggiungi una spedizione, l'app chiama `POST /api/track` del backend locale; il backend chiama Ship24 con la chiave e restituisce stato, corriere ed eventi reali.
4. L'app salva tutto in AsyncStorage e aggiorna le spedizioni attive quando apri la Home o il Live Tracking, e con il pull-to-refresh.

## Regole sui dati

- Nessun dato di tracking finto: stati ed eventi arrivano da Ship24.
- Nessuna posizione GPS inventata: Ship24 restituisce la località solo come testo. Il backend geocodifica quel testo reale con OpenStreetMap; se non riesce, la mappa mostra un avviso.
- La chiave Ship24 non è mai nell'app né nel repository.

## Documentazione

| File | Contenuto |
| --- | --- |
| [DOCUMENTATION.md](DOCUMENTATION.md) | Architettura, design, schermate, flussi |
| [PROGRESS.md](PROGRESS.md) | Avanzamento |
| [CHANGELOG.md](CHANGELOG.md) | Registro modifiche |
| [INSTALLATION.md](INSTALLATION.md) | Installazione e avvio |
| [API.md](API.md) | Ship24 e API del backend locale |
| [DATABASE.md](DATABASE.md) | Schema Supabase precedente + archivio locale |
| [SECURITY.md](SECURITY.md) | Gestione della chiave e limiti |
| [TESTING.md](TESTING.md) | Test eseguiti e checklist iPhone |
| [ESTIMATE.md](ESTIMATE.md) | Stima tempi e costi |

## Novità v1.2

- Liquid Glass nativo Apple (`expo-glass-effect`) su barra di navigazione, intestazione Home e Live Tracking, con sfocatura `expo-blur` dove il Liquid Glass non è disponibile.
- Tendina degli aggiornamenti in Live Tracking trascinabile e richiudibile (maniglia + freccia).
- Pulsante IT/EN vicino alla campanella (Home) e nell’intestazione della tendina.
- Workflow GitHub Actions per l’IPA non firmata.
