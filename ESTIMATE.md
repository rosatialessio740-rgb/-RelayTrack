# ESTIMATE — RelayTrack

## Tempi (stima iniziale)

| Fase | Ore |
| --- | --- |
| 1–2 Analisi e configurazione ambiente Windows | 1–2 |
| 3 Progetto Expo, struttura, i18n, documentazione base | 2 |
| 4 Design system scuro/arancione | 3–4 |
| 5 Schermate (18 funzionalità) | 10–14 |
| 6 Database Supabase, RLS, Auth | 3–4 |
| 7 Backend Ship24 | 4–6 |
| 8 Notifiche | 2–3 |
| 9–10 Test iPhone con Expo Go, EAS | 3–4 |
| 11 Documentazione finale | 2–3 |
| **Totale** | **~30–42 ore (4–6 giorni)** |

## Costi e piani gratuiti (budget 0 €)

| Servizio | Piano gratuito | Limiti |
| --- | --- | --- |
| Supabase | Free, 0 € | 500 MB DB, 50.000 utenti attivi/mese, 500.000 invocazioni Edge Functions/mese, pausa dopo inattività prolungata, niente backup automatici |
| Ship24 | Free, 0 € | quota mensile ridotta di spedizioni (ordine di grandezza: 10/mese + bonus iniziale secondo il piano); oltre serve un piano a pagamento |
| Expo / EAS | Free, 0 € | Expo Go gratuito; EAS Build free con numero limitato di build mensili a bassa priorità |
| Nominatim (OpenStreetMap) | gratuito | uso moderato, max ~1 richiesta/secondo, User-Agent obbligatorio |
| Apple Developer Program | **99 USD/anno** | necessario per build iOS installabile fuori da Expo Go, TestFlight, App Store e push remote APNs |

## Gratuito vs a pagamento
- **0 €:** sviluppo su Windows, test su iPhone 14 con Expo Go, Auth/DB/Edge Functions, tracking reale Ship24 entro la quota gratuita, notifiche in-app.
- **A pagamento:** Apple Developer Program per distribuzione iOS e push remote in produzione; piani Ship24 oltre la quota gratuita.

Nessun servizio a pagamento è stato attivato.
