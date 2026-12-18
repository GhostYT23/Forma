# Architettura

## Struttura

- `Sources/FormaCore`: modelli value type Codable/Sendable, calcoli, ricerca indicizzata, protocollo repository, provider e statistiche. Compila separatamente su Linux e macOS.
- `Sources/FormaCore/Resources/catalog.json`: catalogo USDA deterministico, caricato da `Bundle.module` nell’actor `Catalog`.
- `App/Store.swift`: stato osservabile MainActor, dependency boundary, gestione errori, navigazione per data. Le modifiche vengono pubblicate solo dopo un salvataggio riuscito.
- `App/Persistence.swift`: adapter SwiftData su `@ModelActor`, schema V1 e piano di migrazione. Singoli record per voci di diario, allenamenti, peso e cache; metadata per configurazione e collezioni piccole.
- `App/*`: schermate SwiftUI e adattatori di fotocamera; componenti in `Design.swift`.
- `Tests`: XCTest del dominio e networking con URLProtocol controllato; test di payload live opzionali.
- `UITests`: test di interfaccia per il simulatore iOS.

## Profilo, obiettivi e ricerca

`PlanSetup` gestisce localmente i passaggi del questionario. `GoalPlanner` restituisce una stima del mantenimento e gli obiettivi modificabili. Solo la conferma in `GoalsView` passa da `Store.update` e `AppState.confirmPlan`. La proprietà opzionale `intent` usa il formato Codable esistente nei metadata V1. La sua assenza non riapre il questionario di un utente già configurato. La sincronizzazione usa lo stesso snapshot. Età, misure, coefficiente e attività non sono campi di AppState.

`Catalog` indicizza anche le parole dei nomi normalizzati per il punteggio. Una coda con priorità conserva al massimo i risultati richiesti con il peggiore in cima. Solo la pagina finale viene ordinata. La coda usa lo stesso confronto per rilevanza, nome e ID. Questo limita il lavoro di ordinamento a O(n log k) per n candidati e k risultati, con un costo aggiuntivo in memoria per l’indice delle parole.

## Decisioni

### Valori e snapshot

Un valore assente dalla mappa nutrienti è sconosciuto. Uno zero presente è un dato. `partial` si propaga nelle ricette e nelle somme; un totale noto ma incompleto viene segnalato. Double mantiene la precisione dei dati di fonte; arrotondamento solo nella UI. Input non finiti, negativi e quantità nulle vengono respinti.

`DiaryEntry` incorpora una copia del `Food` con fonte, unità, quantità di riferimento e nutrienti. Il totale è verificato rispetto allo snapshot. Una modifica al catalogo o alla ricetta non riscrive il passato. Le copie creano nuovi UUID.

### Unità

Ogni alimento ha una base g/ml/porzione e una quantità di riferimento. Le porzioni contengono quantità della stessa base. Nessuna densità universale o conversione automatica grammi/millilitri. Per OFF l’utente conferma la base dell’etichetta perché `_100g` può descrivere una tabella per 100 ml. Le conversioni di unità massiche dei nutrienti sono esplicite; niente conversioni IU o equivalenti biologici non documentati.

### Persistenza

`StateRepository` separa stato e tecnologia. iOS usa SwiftData; `JSONStateRepository` è il repository portabile per test ed export programmatico. Entrambi validano prima del salvataggio. L’adapter SwiftData indicizza le righe al caricamento. Confronta lo stato con l’ultimo commit riuscito e codifica in JSON solo i record modificati. Aggiornamenti e cancellazioni avvengono nella stessa transazione con rollback su errore.

Il metadata ha una versione numerica; le versioni future vengono rifiutate e non azzerate. `FormaSchemaV1` e `FormaMigrationPlan` costituiscono il punto d’ingresso per migrazioni future: non esistono ancora versioni storiche da migrare.

Lo stato viene caricato integralmente in memoria; le scritture confrontano i record. È una scelta semplice per questa prima versione, **non una promessa di scalabilità illimitata**. Prima di storici pluriennali molto grandi, introdurre query SwiftData per intervallo, comandi di aggiornamento puntuali e aggregazioni incrementali. Il catalogo alimentare è separato dal diario.

### Concorrenza e rete

Catalogo, provider e repository sono actor. Parsing, importazione catalogo e scritture SwiftData avvengono fuori dal MainActor. La UI disabilita temporaneamente azioni durante il commit; in caso di errore mantiene lo stato precedente. Niente singleton applicativi.

Ricerca locale con indice invertito, vocabolario ordinato per prefisso e nomi normalizzati in memoria, normalizzazione di accenti/case, sinonimi e fallback a una modifica ortografica. Limite 80 risultati UI. Preferiti e recenti vengono filtrati prima del limite. Le ricerche locali obsolete vengono scartate. Il tasto Cerca della tastiera resta locale. OFF solo tramite il comando dedicato o barcode, con cache di un’ora per ricerche e barcode (fino a 48 pagine e 96 prodotti), intervalli minimi e cooldown condiviso su 429/503. Retry manuale; nessun loop automatico di retry. Timeout 20 secondi.

### Date e statistiche

Il diario usa `LocalDay` gregoriano salvato come data civile, senza reinterpretazione retroattiva in UTC. Le misurazioni hanno timestamp. I giorni non registrati non sono riempiti con zeri nelle calorie. Il grafico delle calorie aggrega le voci del periodo in una sola passata. Per il peso, misurazioni multiple diventano una media giornaliera; la linea mobile considera i giorni realmente osservati nella finestra.

### Nutrienti e incertezza

La copertura è il numero di voci completamente note per nutriente diviso per le voci registrate. Non è una percentuale dell’introito reale né un criterio clinico. Una valutazione sotto/al riferimento richiede almeno sette giorni, tutti dichiarati completi, ogni giorno con voci e copertura 100%. I riferimenti sono configurati manualmente. Nessuna raccomandazione alimentare automatica finché non esistono riferimenti, preferenze e allergie strutturati.

### Allenamenti

Ogni variazione confermata salva la sessione. Una serie aperta in modifica è una bozza fino a Salva. La scadenza del timer è un timestamp persistito; la UI ricalcola il residuo al ritorno. Niente avvisi sonori o notifiche in background in questa versione. Volume: carico esterno positivo × ripetizioni, solo serie completate non warm-up; assistenza e corpo libero non diventano falsi carichi totali. Epley solo tra 1 e 10 reps, esplicitamente stimato.

### Integrazioni Apple

HealthKit espone alla schermata Salute soltanto letture transitorie. L’OCR usa Vision per riconoscere testo, poi passa i valori proposti all’editor dell’alimento. I test del package coprono il parser senza fotocamera. Il widget legge un riepilogo giornaliero condiviso nell’App Group. Il processo dell’estensione non apre lo store SwiftData.

CloudKit usa il database privato e un asset per l’archivio. L’app conserva lo stato dell’ultimo scambio per distinguere una modifica locale da una remota. Lo scambio dipende dall’attivazione volontaria e dalle credenziali iCloud del dispositivo. In caso di modifiche concorrenti l’utente sceglie quale copia mantenere.

## Rischi residui

- Controllare [Forma checks](https://github.com/GhostYT23/Forma/actions/workflows/ios.yml) per la compilazione Apple e le prove su simulatore di ciascuna revisione del codice.
- Store SwiftData, fotocamera e protezione file richiedono verifica sul dispositivo.
- OFF usa un endpoint legacy per full-text: adapter isolato per futura migrazione; niente backend gestito.
- Ricerca italiana ampia tramite sinonimi, ma traduzioni nominali ancora limitate.
- Differenze fra carboidrati USDA e UE conservate e segnalate; futura normalizzazione da progettare separatamente con metadati di derivazione.
