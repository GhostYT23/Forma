# Lavorare su Forma

Leggi [copyright](COPYRIGHT.md), [licenze dei dati](THIRD_PARTY_NOTICES.md) e [regole della comunità](CODE_OF_CONDUCT.md). Al materiale originale si applica la [licenza MIT-NC personalizzata](LICENSE). Per segnalare problemi o suggerire una modifica usa [Assistenza](.github/SUPPORT.md) con esempi fittizi. Per proporre codice concorda prima l’ambito e i diritti con il titolare.

## Progetti

Apri `Forma.xcodeproj` con Xcode 16 o successivo per l’edizione personale. Il target app utilizza la condizione `FORMA_PERSONALE` e non richiede entitlements speciali. Il progetto `Apple/FormaCompleta.xcodeproj` include l’estensione e gli UI test. Entrambi gli schemi si chiamano **Forma**. Se aggiungi sorgenti ai target, rigenera i due progetti con `python3 Scripts/generate_project.py` e controlla il diff.

## Configurazione Apple

Per l’edizione completa su dispositivo usa lo stesso team abilitato per app e widget. Configura HealthKit, iCloud con CloudKit e App Groups. Gli identificativi di riferimento sono `iCloud.it.giacomo.Forma` e `group.it.giacomo.Forma`. Se li cambi, allinea target, entitlements e `WidgetSnapshot.appGroup` e rigenera i progetti. Per TestFlight verifica il tipo `FormaSnapshot` nell’ambiente di sviluppo e pubblica lo schema in produzione.

## Test

Esegui dalla radice con Swift 6. Per i test del solo package puoi usare Linux o macOS.

```sh
swift test -j 2
swift test -c release -j 2
swift test -c release --filter TimingTests
```

Per includere i due test facoltativi sulle risposte di staging Open Food Facts usa il seguente procedimento. Lo script legge due esempi pubblici e non invia il diario.

```sh
python3 Scripts/check_live_api.py .live
FORMA_LIVE_FIXTURES="$PWD/.live" swift test -c release
```

Su Mac avvia un simulatore con iOS 18 o successivo e sostituisci UUID con il suo identificativo.

```sh
xcrun simctl list devices available
xcodebuild -project Forma.xcodeproj -scheme Forma -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build
xcodebuild -project Apple/FormaCompleta.xcodeproj -scheme Forma -destination 'platform=iOS Simulator,id=UUID' -parallel-testing-enabled NO test
```

Gli UI test in Debug usano `UITests.store`. Usa un simulatore dedicato e dati sintetici. Per cambi al salvataggio verifica compatibilità V1, obiettivi per data, sincronizzazione facoltativa e conservazione dello storico.

## Release

Aggiorna versione e build nel generatore, rigenera entrambi i progetti e aggiorna [CHANGELOG.md](CHANGELOG.md). **Forma checks** verifica i due progetti, le impostazioni di firma, il package e l’interfaccia. **Forma release** può essere avviato manualmente per produrre artefatti. Un tag `vX.Y.Z` corrispondente alla versione apre anche una bozza su GitHub.

Prima della pubblicazione controlla l’esito di entrambi i flussi, il primo avvio, il contenuto dei pacchetti e le impronte SHA-256. Rivedi l’immagine del simulatore e le note di rilascio. Mantieni i riferimenti alle licenze dei dati e indica chiaramente la necessità della firma Apple. La pubblicazione su App Store richiede verifiche separate.
