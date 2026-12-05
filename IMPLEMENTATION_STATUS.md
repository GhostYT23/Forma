# Stato dell’implementazione — 5 dicembre 2026

**“Implementato” significa codice collegato alle funzioni dell’app. Non significa verificato su iPhone.** Build iOS e QA visiva sono pendenti, perché l’ambiente di consegna è Linux.

| Area | Stato | Contenuto / limite |
|---|---|---|
| Progetto e architettura | Implementato | Xcode project, package locale, core testabile, schema SwiftData V1, adapter actor |
| Dashboard e navigazione | Implementato, QA Apple pendente | Cinque sezioni, calorie/macro, pasti, acqua, tema sistema/chiaro/scuro |
| Onboarding | Parziale | Nome e obiettivi manuali; niente stima Mifflin, profilo antropometrico o preferenze alimentari strutturate |
| Diario | Implementato | Data, pasti, quantità, modifica, spostamento data/pasto, duplicazione, copia giornata o singolo pasto, undo eliminazioni |
| Pasti | Implementato | Creazione, modifica, ordine, nascondi, eliminazione con migrazione dello storico |
| Catalogo | Implementato | 7.793 record autentici USDA, sinonimi, 191 nomi italiani; no traduzione completa |
| Ricerca remota | Implementato | OFF esplicita, filtro Italia, paginazione, cancellazione, cache e rate limit |
| Barcode | Implementato, prova dispositivo pendente | VisionKit, fallback AVFoundation, EAN-8/13 e UPC-A via EAN-13, torcia, manuale, checksum |
| Alimenti personali | Implementato | Nutrienti facoltativi, zero distinto da assente, modifica e cancellazione; Quick Add tramite alimento personale |
| Porzioni | Parziale | g/ml/porzione e porzioni USDA; non parser universale di porzioni commerciali |
| Ricette | Implementato | Ingredienti modificabili, quantità, ordine, duplicazione, porzioni, resa, snapshot storici |
| Pasti salvati separati | Non implementato | Copia pasti disponibile; nessuna entità SavedMeal |
| Micronutrienti | Parziale | Dati noti, copertura, contributi, riferimenti manuali, confronto su periodi completi; no EFSA/LARN incorporati |
| Suggerimenti alimentari | Non implementato | Mancano preferenze/allergie strutturate; nessun suggerimento inventato |
| Allenamenti | Implementato / parziale | 24 esercizi, personalizzati, schede da sessioni, serie/tipi/RIR/carichi, timer, storico, volume, stima 1RM. No superserie, RPE o editor completo delle schede |
| Corpo | Parziale | Peso e media mobile; no circonferenze, BF, foto private |
| Analisi | Parziale | Calorie 7/30/90 giorni, nutrienti 1/7/14/30 giorni, peso, progressi esercizi. No intervallo arbitrario o report avanzati |
| Persistenza | Implementata, integrazione iOS pendente | SwiftData transazionale per record; load intero in memoria da ottimizzare per grandi archivi |
| Privacy/export | Implementato / verifica pubblicazione pendente | Archivio locale con sincronizzazione iCloud facoltativa, export JSON, cancellazione; no import backup UI, no revisione legale/App Store |
| HealthKit | Implementato, prova su iPhone pendente | Lettura su richiesta di passi, energia attiva e peso del giorno |
| Widget | Implementato, prova su dispositivo pendente | Riepilogo di energia e acqua con App Group |
| Notifiche/App Intents | Non implementati | Il timer riprende al ritorno in app |
| OCR etichette | Implementato, prova fotografica su iPhone pendente | Riconoscimento Vision con revisione prima del salvataggio |
| Sincronizzazione | Implementata, prova multi-dispositivo pendente | Snapshot CloudKit privato, attivazione volontaria e scelta esplicita in caso di conflitto |
| Accessibilità | Parziale | Componenti nativi, etichette, ViewThatFits, niente animazioni obbligatorie. VoiceOver/Dynamic Type/paesaggio da verificare su Apple |
| Test | Eseguiti sul core | Report in Docs/VALIDATION.md. Test UI scritti ma non eseguiti |

## Criteri di accettazione del capitolato

I flussi 3–18 hanno implementazioni per i casi fondamentali indicati sopra; scanner, persistenza SwiftData e interfaccia richiedono prova integrata. Il criterio 1 (avvio reale su iPhone) **non è verificato**. Il criterio 19 è soddisfatto per il core testato, non per l’intera app. Il criterio 20 richiede revisione visiva reale. Il progetto non viene dichiarato “completo” rispetto a tutti i criteri.

## Prossima verifica obbligatoria su Mac

1. Build simulatore e risoluzione di eventuali errori Apple SDK non rilevabili dal parser Linux.
2. Eseguire gli smoke test UI e verificare persistenza dopo force quit e aggiornamento app.
3. Provare scanner su iPhone, permessi negati, torcia, orientamenti e assenza di connessione.
4. Verificare Dark/Light, testo accessibilità, tastiera decimale italiana, iPad e schermo piccolo.
5. Profilare store e aggregazioni su 10.000+ voci; rendere puntuali le scritture prima di ampliare lo storico supportato.
6. Integrare riferimenti autorevoli e preferenze/allergie prima di sviluppare suggerimenti.
