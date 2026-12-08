# Forma

Forma is an iOS app for nutrition and strength training. It uses SwiftUI and SwiftData to keep meals, workouts, and goals on the device. Core food search works offline; looking up packaged products is a separate action.

- **Nutrition:** meal diary, recipes, macros, and micronutrient tracking.
- **Training:** workout history, sets, reps, loads, RIR, and a rest timer.
- **Food lookup:** 7,793 offline USDA SR Legacy records, a separate bundled Open Food Facts barcode index, online fallback, and on-device label OCR.

**Try it:** [log a meal offline](#prima-prova-concreta). **Engineering:** [architecture](Docs/ARCHITECTURE.md), [search benchmark](Docs/VALIDATION.md#prestazioni-misurate), and [CI runs](https://github.com/GhostYT23/Forma/actions). The Linux benchmark for nine local searches went from 312.2 ms to 21.3 ms; this is a core-logic benchmark, not an iPhone measurement.

**Quick start:** Open `Forma.xcodeproj` in Xcode 16 or later. Run the **Forma** scheme on an iOS 18+ simulator or use your Personal Team for a physical device. See the Italian setup guide below for the full Apple integrations and signing steps.

## Portfolio and licensing

Forma is public as a portfolio project. The original source code and project materials are **not open-source licensed**; see the [copyright notice](COPYRIGHT.md). The bundled USDA catalogue remains **CC0 1.0**. The Open Food Facts-derived barcode database remains **ODbL 1.0** (individual contents: **DbCL 1.0**). See [third-party notices](THIRD_PARTY_NOTICES.md) for attribution and dataset links.

## Installare Forma sul proprio iPhone con Personal Team

1. Apri **`Forma.xcodeproj`** dalla cartella principale del repository con Xcode 16 o successivo. Nella barra in alto scegli lo schema **Forma** e il tuo iPhone con iOS 18 o successivo.
2. Nel navigatore a sinistra seleziona il progetto blu **Forma**, poi **TARGETS → Forma → Signing & Capabilities**. Attiva **Automatically manage signing** e scegli il tuo **Personal Team**. Puoi aggiungere il tuo account Apple da **Xcode → Settings → Accounts**.
3. Premi **⌘R**. Il progetto personale ha un unico target app e include diario, allenamenti, barcode e lettura delle etichette con OCR.

Se Xcode mostra ancora **FormaPersonale**, **FormaWidget** o **FormaUITests** tra i target, chiudi la finestra. Dal Finder apri **`Forma.xcodeproj`** nella copia appena aggiornata. Controlla sotto **TARGETS** che ci sia solo **Forma**. Entrambi i progetti hanno uno schema chiamato **Forma**, quindi il solo nome nella barra in alto non identifica il progetto.

### Aggiornare conservando il diario

Per aggiornare un’installazione esistente, mantieni il team e il **Bundle Identifier** usati per installarla. Il valore predefinito è `it.giacomo.Forma`. Se nella tua copia precedente lo avevi personalizzato, reinserisci lo stesso valore nel target **Forma**. Premi **⌘R** per aggiornare la copia già installata. Disinstallare l’app elimina il diario locale. Un bundle identifier diverso crea un’installazione con un archivio separato.

## Progetto completo con Salute, widget e iCloud

1. Dalla cartella principale apri **`Apple/FormaCompleta.xcodeproj`** e scegli lo schema **Forma**. Questo progetto include l’estensione **FormaWidget** e il target **FormaUITests**.
2. Per il simulatore seleziona un iPhone con iOS 18 o successivo. Per installare su un iPhone fisico, seleziona in **Signing & Capabilities** lo stesso team Apple Developer abilitato per app e widget.
3. Configura per l’app **HealthKit**, **iCloud / CloudKit** (container `iCloud.it.giacomo.Forma`) e **App Groups** (`group.it.giacomo.Forma`). App ed estensione devono appartenere al medesimo App Group. Se usi identificatori propri, allineali alle configurazioni dei target, agli entitlements e ai valori usati nel codice, poi rigenera i progetti.
4. Per distribuire la sincronizzazione, crea il primo archivio nell’ambiente CloudKit Development, verifica il tipo `FormaSnapshot` e pubblica il suo schema in Production dalla CloudKit Console prima di TestFlight.

## Integrazioni

| Funzione | Come usarla |
| --- | --- |
| Salute | Apri **Oggi → Impostazioni → Salute** e tocca **Leggi da Salute**. Forma mostra passi, energia attiva e ultima pesata di oggi secondo i permessi concessi. |
| Etichette | Nella creazione di un alimento personale apri lo scanner dell’etichetta, scatta una foto o sceglila dalla libreria. Controlla base, valori e unità prima di salvare. |
| Widget | Dalla schermata Home aggiungi il widget di Forma per vedere energia e acqua di oggi. Apri l’app almeno una volta per popolarlo. |
| Sincronizzazione | In **Impostazioni → Sincronizzazione iCloud**, abilita il servizio sui dispositivi dello stesso account Apple. Su una nuova installazione puoi accedere a iCloud anche dalla schermata di benvenuto. Se hai modificato entrambe le copie offline, Forma chiede quale archivio completo conservare. Puoi esportare prima la copia locale in JSON. |

## Prima prova concreta

- Apri **Diario → Pranzo → Aggiungi alimento**.
- Cerca **pollo**, anche in modalità aereo, e seleziona **Petto di pollo senza pelle e ossa, crudo**, USDA `171077`.
- Inserisci **180 g**: il valore energetico del record incluso diventa **216 kcal**; le proteine diventano **40,5 g**.
- Aggiungi al pasto. Apri Oggi, poi chiudi e riapri l’app per controllare la persistenza sul tuo dispositivo.
- Da **Diario → … → Gestisci pasti** crea uno spuntino.
- Per un prodotto confezionato apri **Aggiungi → Scansiona un barcode** oppure **Registra un alimento → Scansiona un prodotto confezionato**. Forma riconosce 330.709 codici dal catalogo commerciale incluso e cerca gli altri nel database mondiale Open Food Facts. Verifica sull’etichetta i valori e la base per 100 g/100 ml prima di confermare.

## Funzioni implementate

- Dashboard, diario navigabile per data, tre pasti iniziali e pasti personalizzati, riordino e gestione dello storico quando elimini un pasto.
- Catalogo offline di **7.793 record USDA SR Legacy**, 191 nomi italiani curati e sinonimi italiani per le ricerche comuni. Molti nomi rimangono in inglese. Tra i nomi italiani trovi anche pasta integrale, fiocchi di latte, tofu, sgombro e burro di arachidi. Nel dettaglio puoi riprendere l’ultima quantità registrata con la stessa unità.
- Ricerca locale indicizzata, cancellazione dei risultati superati, preferiti, recenti, alimenti personali e ricette.
- Ricerca online esplicita per prodotti commercializzati in Italia; barcode Open Food Facts; cache locale dei prodotti usati. Non viene fatta una richiesta remota per ogni lettera.
- Scanner VisionKit con fallback AVFoundation, torcia, permessi, blocco letture duplicate e codice manuale.
- Quantità decimali, porzioni specifiche, dati mancanti distinti da zero, copie del diario, modifica delle voci e annullamento dell’ultima eliminazione di alimenti.
- Ricette con ingredienti, quantità, porzioni o resa finale in grammi; snapshot storici indipendenti dalle modifiche successive.
- Nutrienti conosciuti e copertura dei dati, riferimenti **manuali**, confronto prudente su periodi completi. Nessuna diagnosi o prescrizione.
- Libreria di 24 esercizi più esercizi personali; sessioni persistenti, serie, carichi anche assistiti, ripetizioni, RIR, tipi di serie, timer, schede ricavate dagli allenamenti, storico e 1RM stimato distinto dal carico realmente eseguito.
- Peso con misurazioni multiple, media giornaliera e media mobile dei giorni osservati; acqua e grafici calorici.
- Obiettivi generali o specifici per data, modalità chiara/scura, controlli nativi con Dynamic Type, export JSON e cancellazione dei dati.

## Struttura della repo

- `App/` contiene le viste SwiftUI, lo store e gli adattatori per i servizi Apple.
- `Sources/FormaCore/` contiene i modelli, il catalogo e la logica testabile senza iOS.
- `Widget/` contiene il target WidgetKit. L’estensione legge solo il riepilogo condiviso.
- `Tests/` contiene i test del package e `UITests/` quelli eseguiti su simulatore.

Entrambi i progetti Xcode sono versionati. Dopo aver aggiunto o spostato file dei target, esegui `python3 Scripts/generate_project.py` e includi i progetti rigenerati nello stesso commit. La CI verifica la riproducibilità, esegue i test del package e compila l’app per il simulatore.

Per i dettagli tecnici consulta [architettura](Docs/ARCHITECTURE.md), [fonti dati](Docs/DATA_SOURCES.md), [stato delle funzionalità](Docs/IMPLEMENTATION_STATUS.md) e [verifiche](Docs/VALIDATION.md).

## Test su Mac

```sh
swift test
xcodebuild -project Forma.xcodeproj -scheme Forma \
  -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
xcrun simctl list devices available
# Sostituisci l’UUID con un simulatore iPhone disponibile:
xcodebuild -project Apple/FormaCompleta.xcodeproj -scheme Forma \
  -destination 'platform=iOS Simulator,id=UUID_DEL_SIMULATORE' \
  CODE_SIGNING_ALLOWED=NO test
```

I test UI usano un archivio separato `UITests.store` nei build Debug. Non usano il diario personale.

Per testare anche il parsing di risposte reali OFF, senza modificare il servizio:

```sh
python3 Scripts/check_live_api.py .live
FORMA_LIVE_FIXTURES="$PWD/.live" swift test
```

Senza `FORMA_LIVE_FIXTURES` i due test dei payload live risultano esplicitamente saltati. Gli altri test non dipendono dalla rete. I risultati di ogni push sono disponibili nella scheda Actions del repository.

## Dati e privacy

SwiftData è l’archivio locale. Quando abiliti la sincronizzazione, Forma invia il suo archivio al database CloudKit privato del tuo account Apple. Il riepilogo HealthKit viene letto in memoria. Vision elabora le etichette sul dispositivo. Al widget arrivano i totali giornalieri e i relativi obiettivi. Solo le richieste esplicite di ricerca e barcode vengono inviate a Open Food Facts.

Le ricerche commerciali usano dati collaborativi che possono essere incompleti o errati. Verifica l’etichetta. I carboidrati USDA sono totali per differenza e includono le fibre, diversamente dalle etichette UE: Forma conserva la definizione della fonte e la indica nel dettaglio. **Il totale misto di carboidrati non è una normalizzazione perfetta tra convenzioni.** Le calorie dichiarate non vengono sostituite dal calcolo 4/4/9.

L’export JSON contiene tutti i dati personali e le attribuzioni delle fonti. Non è ancora presente un’importazione UI del backup. Il backup iCloud del dispositivo è distinto dalla sincronizzazione dell’app e dipende dalle impostazioni iOS.

Prima di distribuire pubblicamente: configura un User-Agent OFF con contatto reale, verifica licenze e privacy manifest, esegui la matrice QA e completa le funzioni necessarie al prodotto. Nessuna conformità App Store viene dichiarata sulla base dei soli sorgenti.
