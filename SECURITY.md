# SECURITY — RelayTrack

## Versione senza login (23/12/2026)

- L'app non ha account: i dati (spedizioni, eventi, notifiche, profilo) restano solo sul dispositivo, in AsyncStorage.
- La chiave Ship24 è solo in `backend/server/.env` sul PC. `.gitignore` esclude `.env` e `.env.*` (tranne `.env.example`).
- La chiave non è nell'app, nel bundle iOS, nei log del backend (che registrano solo metodo, percorso, stato e durata) né nella documentazione.
- L'app parla solo con il backend locale; solo il backend parla con Ship24.

### Limiti da conoscere
- Il backend locale ascolta su tutte le interfacce (`0.0.0.0:8787`) senza autenticazione, così l'iPhone può raggiungerlo in Wi‑Fi. Chiunque sulla stessa rete locale può chiamarlo e quindi usare la quota Ship24. Usalo su reti fidate e chiudi la finestra del backend quando non serve.
- Il traffico tra iPhone e PC in rete locale è HTTP non cifrato.
- "Cancella dati locali" in Impostazioni elimina i dati dal dispositivo.

## Avviso
Le chiavi Ship24 e Supabase segrete erano state incollate in chat il 23/12/2026: si consiglia di rigenerarle. Nessun valore è riportato nei file del progetto.

## Versione precedente (Supabase)
Prevedeva Supabase Auth, RLS e segreti nelle Edge Functions. Non più usata dall'app; file mantenuti in `backend/supabase/`.
