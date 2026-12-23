# INSTALLATION — RelayTrack (versione senza login)

## Requisiti (Windows 11)
- Node.js (rilevato v26.15.0), npm, Git.
- iPhone 14 con **Expo Go**, sulla stessa rete Wi‑Fi del PC.
- Chiave API Ship24.

Non servono account Supabase, login o file `.env` nell'app.

## 1. Chiave Ship24
La chiave deve stare solo in `backend/server/.env`:
```
SHIP24_API_KEY=<la tua chiave>
PORT=8787
```
Il file è escluso da Git. Se manca, copia `backend/server/.env.example` in `backend/server/.env` e inserisci la chiave.

## 2. Avvio
```powershell
cd C:\Users\Alegr\Projects\RelayTrack
powershell -ExecutionPolicy Bypass -File .\start-relaytrack.ps1
```
Lo script:
1. controlla `backend/server/.env`;
2. avvia `node backend/server/index.mjs` in una finestra separata (se la porta 8787 è libera);
3. verifica `http://localhost:8787/health`;
4. esegue `npm install` in `mobile/` se manca `node_modules`;
5. avvia `npx expo start`.

Se Windows Firewall chiede, consenti **Node.js** sulle reti private: serve sia per Expo (porta 8081) sia per il backend (porta 8787).

## 3. iPhone
1. Apri la fotocamera e inquadra il QR code mostrato da Expo.
2. L'app si apre in Expo Go: splash → onboarding → Home.
3. Vai in Impostazioni → "Verifica connessioni": deve risultare "Connesso".

### Modalità tunnel
Con `npx expo start --tunnel` l'app non può ricavare l'IP del PC. In Impostazioni inserisci l'URL del backend (es. `http://192.168.1.10:8787`, con l'IP locale del PC) oppure imposta `EXPO_PUBLIC_API_URL` in `mobile/.env`.

## 4. Avvio manuale (alternativa)
```powershell
cd C:\Users\Alegr\Projects\RelayTrack\backend\server
node index.mjs
# in un'altra finestra:
cd C:\Users\Alegr\Projects\RelayTrack\mobile
npx expo start
```

## 5. Versione precedente con Supabase
I file in `backend/supabase/` sono rimasti invariati ma non sono più usati dall'app.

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


## 7. Nuove dipendenze (v1.2)

```powershell
cd C:\Users\Alegr\Projects\RelayTrack\mobile
npx expo install expo-glass-effect expo-blur
npx expo install --check
```
