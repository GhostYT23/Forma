# Forma — nutrizione e allenamenti per iOS

Prima versione nativa SwiftUI, iOS 18+, local-first e senza account. Il progetto contiene codice operativo e un catalogo reale; non è una demo con dati di diario inventati. **Non è ancora una release commerciale verificata su iPhone.**

## Apri e installa

1. Estrai l’archivio. Apri **`Forma.xcodeproj`**, nella cartella `Forma`, con Xcode 16 o successivo (Swift 6).
2. Seleziona lo schema **Forma**. Il package locale `FormaCore` viene risolto automaticamente: non servono CocoaPods, XcodeGen o chiavi API.
3. Per il simulatore, scegli un iPhone con iOS 18 o successivo e premi **⌘R**. Il simulatore permette di provare diario e ricerca, ma non la fotocamera reale.
4. Per il tuo iPhone: collegalo al Mac, autorizza il computer e abilita la modalità sviluppatore quando iOS lo richiede. In **target Forma → Signing & Capabilities** seleziona il tuo **Team** e lascia **Automatically manage signing**. Se il bundle identifier è già occupato, cambia `it.giacomo.Forma` in un identificativo univoco.
5. Seleziona il dispositivo e premi **⌘R**. Con un account Apple gratuito la firma per uso personale ha limiti di durata: quando scade, esegui nuovamente da Xcode. Non cancellare l’app per aggiornarla: usa nuovamente Run con lo stesso bundle identifier per preservare i dati.
6. Al primo avvio conferma o modifica gli obiettivi. I numeri iniziali sono esempi, non una stima personalizzata.

Il file ZIP contiene anche `Package.swift`: aprirlo da solo mostra il nucleo Swift, **non l’app iOS**. Per l’app apri il `.xcodeproj`.

## Prima prova concreta

- Apri **Diario → Pranzo → Aggiungi alimento**.
- Cerca **pollo**, anche in modalità aereo, e seleziona **Petto di pollo senza pelle e ossa, crudo**, USDA `171077`.
- Inserisci **180 g**: il valore energetico del record incluso diventa **216 kcal**; le proteine diventano **40,5 g**.
- Aggiungi al pasto. Apri Oggi, poi chiudi e riapri l’app per controllare la persistenza sul tuo dispositivo.
- Da **Diario → … → Gestisci pasti** crea uno spuntino.
- Per un prodotto confezionato usa il pulsante barcode oppure **Cerca prodotti confezionati online**. Verifica sull’etichetta i valori e la base per 100 g/100 ml prima di confermare.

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

## Verifiche e limiti della consegna

Leggi `Docs/VALIDATION.md` per i risultati effettivamente eseguiti. Il nucleo Swift viene compilato e testato su Linux; i sorgenti dell’app sono controllati sintatticamente. **Questi controlli non sostituiscono una compilazione iOS.** In questo ambiente non sono disponibili Xcode, SDK iOS o simulatore Apple: build completa, test UI, fotocamera, SwiftData su dispositivo e resa visiva restano da verificare su Mac/iPhone.

`IMPLEMENTATION_STATUS.md` distingue implementato, parziale e non implementato. In particolare: niente HealthKit, OCR, widget, notifiche, cloud, backend di ricerca, suggerimenti alimentari filtrati per allergie o libreria EFSA/LARN. L’API USDA live non serve per il catalogo incluso e non è integrata nell’app. Nessun pulsante promette questi servizi.

## Test su Mac

```sh
swift test
xcodebuild -project Forma.xcodeproj -scheme Forma \
  -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
xcrun simctl list devices available
# Sostituisci l’UUID con un simulatore iPhone disponibile:
xcodebuild -project Forma.xcodeproj -scheme Forma \
  -destination 'platform=iOS Simulator,id=UUID_DEL_SIMULATORE' \
  CODE_SIGNING_ALLOWED=NO test
```

I test UI usano un archivio separato `UITests.store` nei build Debug. Non usano il diario personale.

Per testare anche il parsing di risposte reali OFF, senza modificare il servizio:

```sh
python3 Scripts/check_live_api.py .live
FORMA_LIVE_FIXTURES="$PWD/.live" swift test
```

Senza `FORMA_LIVE_FIXTURES` i due test dei payload live risultano esplicitamente saltati. Gli altri test non dipendono dalla rete. È inclusa una configurazione GitHub Actions per build iOS e test, **non eseguita o pubblicata automaticamente**.

## Dati e privacy

Il diario non viene inviato ad alcun server. Solo le ricerche testuali e i barcode richiesti vanno a Open Food Facts. Le immagini della fotocamera non vengono caricate. Il catalogo USDA è incluso nell’app; non vengono salvati segreti API. SwiftData usa uno store locale con CloudKit disattivato e cartella con protezione iOS.

Le ricerche commerciali usano dati collaborativi che possono essere incompleti o errati. Verifica l’etichetta. I carboidrati USDA sono totali per differenza e includono le fibre, diversamente dalle etichette UE: Forma conserva la definizione della fonte e la indica nel dettaglio. **Il totale misto di carboidrati non è una normalizzazione perfetta tra convenzioni.** Le calorie dichiarate non vengono sostituite dal calcolo 4/4/9.

L’export JSON contiene tutti i dati personali e le attribuzioni delle fonti. Non è ancora presente un’importazione UI del backup. Il backup iCloud del dispositivo è distinto dalla sincronizzazione dell’app e dipende dalle impostazioni iOS.

Prima di distribuire pubblicamente: configura un User-Agent OFF con contatto reale, verifica licenze e privacy manifest, esegui la matrice QA e completa le funzioni necessarie al prodotto. Nessuna conformità App Store viene dichiarata sulla base dei soli sorgenti.
