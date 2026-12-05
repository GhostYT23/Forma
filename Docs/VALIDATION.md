# Report di verifica

## Integrazioni di dicembre 2026

Su Linux con Swift 6.0.3 sono passati tutti i 66 test Release, incluse le fixture Open Food Facts. I casi aggiunti coprono colonne e unità delle etichette, snapshot del widget, conflitti tra dispositivi e ripristino su una nuova installazione. Il workflow **Forma checks** pubblica per ogni commit l’esito di build e test su macOS. Autorizzazioni Salute, riconoscimento dalla fotocamera e scambio su due iPhone firmati richiedono una verifica con dispositivi reali.

## Misurazioni precedenti

Esecuzione: 20 novembre 2026. Ambiente Linux x86_64, Swift 6.0.3.

## Eseguito

| Verifica | Esito |
|---|---|
| Build del package FormaCore | Superata |
| XCTest dominio, catalogo, persistenza JSON, networking, statistiche | **57 test, 0 errori**, 6,23 secondi (Release) |
| Payload reali di staging Open Food Facts | Parsing Swift delle risposte reali di lookup e ricerca acquisite nella verifica precedente |
| Petto di pollo crudo USDA 171077, 180 g | 216 kcal; calcolo proporzionale verificato |
| Catalogo | 7.793 record, unità verificate dall’importatore, provenienza presente, hash nel manifest |
| Benchmark locale nel test | Sei ricerche sul catalogo; valore effettivo nel log allegato. Limite del test: meno di 3 secondi complessivi |
| Sintassi di tutti i sorgenti app e UI test | Controllata con parser Swift |
| project.pbxproj, Info.plist, PrivacyInfo.xcprivacy | Sintassi plist valida |
| Formattazione sorgenti | swift-format |

Comando della suite completa eseguita:

```sh
FORMA_LIVE_FIXTURES=/percorso/fixture-staging swift test -c release --package-path Forma
```

`swift-tests.log` contiene l’output integrale. La riga finale “0 tests passed” appartiene al runner Swift Testing, che non contiene test in questo progetto; la suite pertinente è **XCTest: 57 test eseguiti**.

## Prestazioni misurate

Build Release Swift 6.0.3 sullo stesso ambiente Linux x86_64. Mediana di tre esecuzioni del corpo di ogni benchmark, dopo il caricamento del catalogo. I tempi misurano la logica Swift. La latenza di interfaccia su iPhone richiede Instruments o un test su dispositivo.

| Operazione | Versione precedente | Versione aggiornata |
|---|---:|---:|
| Nove ricerche consecutive su 7.793 alimenti, inclusi lista iniziale, prefissi, ricerca composta e refuso | 312,2 ms | 21,3 ms |
| Calorie giornaliere negli ultimi 90 giorni su 7.300 registrazioni distribuite in 730 giorni | 13,55 ms | 0,74 ms |

Il test riproducibile è `TimingTests.testRepresentativeWorkload`. Il confronto usa gli stessi input in entrambe le versioni. Il catalogo aggiornato include 88 ulteriori nomi italiani. Per tutti i 7.793 record è stata verificata l’uguaglianza di ogni campo diverso dal titolo visualizzato e dai sinonimi.

Il confronto tra salvataggio incrementale e ricostruzione completa verifica aggiunta, modifica e cancellazione di record, inclusi i metadata. La prova verifica la codifica portabile del formato V1. Le transazioni SwiftData reali restano da verificare su piattaforma Apple.

## Copertura sostanziale

- Ricerca italiana al primo avvio, sinonimi e plurali degli alimenti comuni, precedenza del catalogo aggiornato sugli snapshot del diario.
- Ricerca di pollo durante un limite remoto simulato, distinzione fra errori 429 e 503, attese brevi e data HTTP in Retry-After.

- Scaling porzioni, precisione, input invalidi e overflow.
- Zero distinto da assente, somme parziali e loro propagazione.
- Snapshot, modifica quantità, copia giorno, eliminazione pasti con gestione dello storico.
- Ricette per porzione e per resa; ingredienti con dati mancanti.
- Checksum EAN-8/13 e UPC-A, zeri iniziali, input italiano con virgola.
- Date civili, fusi orari e cambio ora legale.
- Copertura nutrienti e condizioni che impediscono falsi segnali di apporto basso.
- Volume esterno, assistenza, riscaldamento, 1RM, routine con identità nuove.
- Round-trip di persistenza JSON, archivio futuro/corrotto preservato.
- Catalogo autentico, accenti/case/errori di digitazione, scope preferiti, performance.
- Parsing OFF, unità massiche, energia dichiarata, deduplicazione, dati invalidi.
- URLSession con URLProtocol controllato: cache, rate limit, 404/429/500, Retry-After.
- Statistiche: giorni calorici mancanti esclusi; media peso per giorno, finestra mobile senza riempimento.

## Verifiche escluse dalla sessione Linux di novembre

- Compilazione/type-checking iOS di SwiftUI, SwiftData, VisionKit e AVFoundation.
- Test UI scritti in `UITests/FormaUITests.swift` (tre smoke test).
- Round-trip dello store **SwiftData** reale e migrazione sul dispositivo. Il test JSON non viene spacciato per questo controllo.
- Avvio su iPhone, permesso camera negato, torcia e fallback hardware.
- QA visiva Dark/Light, Dynamic Type, VoiceOver, paesaggio e iPad.
- Profiling con Instruments o misura dei frame.
- Firma, installazione e distribuzione App Store.

Non è quindi corretto considerare il criterio “app avviata realmente su iPhone” già soddisfatto.
