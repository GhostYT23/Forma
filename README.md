<p align="center">
  <img src="App/Assets.xcassets/AppIcon.appiconset/AppIcon.png" alt="Icona di Forma" width="100">
</p>
<h1 align="center">Forma</h1>
<p align="center"><strong>Il tuo diario, il tuo ritmo.</strong><br>Alimentazione e allenamenti di forza su iPhone e iPad.</p>
<p align="center">
  <a href="https://github.com/GhostYT23/Forma/releases/latest"><img alt="Ultima release" src="https://img.shields.io/github/v/release/GhostYT23/Forma?color=22654a"></a>
  <a href="https://github.com/GhostYT23/Forma/actions/workflows/ios.yml"><img alt="Controlli Forma" src="https://github.com/GhostYT23/Forma/actions/workflows/ios.yml/badge.svg?branch=main"></a>
  <img alt="iOS 18 o successivo" src="https://img.shields.io/badge/iOS-18%2B-22654a">
  <a href="LICENSE"><img alt="Licenza MIT-NC personalizzata" src="https://img.shields.io/badge/licenza-MIT--NC-22654a"></a>
  <img alt="Swift 6" src="https://img.shields.io/badge/Swift-6-e85d32">
</p>

Forma riunisce pasti, acqua, peso e allenamenti in un diario personale. Puoi cercare alimenti offline, registrare una serie in palestra e seguire i progressi senza creare un account.

[Scarica Forma](https://github.com/GhostYT23/Forma/releases/latest) · [Guida e installazione](Docs/GUIDA.md) · [Novità](CHANGELOG.md) · [Assistenza](.github/SUPPORT.md)

<img src="Docs/Images/primo-avvio.png" width="202" align="right" alt="Schermata di benvenuto di Forma su simulatore iPhone con campo nome e scelta tra piano guidato e manuale">

## Il primo piano

**Crea il mio piano** propone una stima delle calorie e una ripartizione tra proteine, carboidrati e grassi. Scegli un obiettivo e il livello di attività, controlla il risultato e modifica i valori prima di confermare. Il nome è facoltativo.

**Ho già un piano** consente di inserire i propri obiettivi senza fornire dati fisici. Se hai già un diario, lo ritrovi all’apertura. Puoi rifare il questionario da **Oggi → Impostazioni → Ricalcola obiettivi**.

La stima è orientativa e pensata per adulti dai 19 ai 78 anni. Per esigenze cliniche rivolgiti a un professionista. [Come funziona il calcolo](Docs/GUIDA.md#metodo-di-calcolo)

<br clear="right">

## Una giornata con Forma

| Momento | Cosa puoi fare |
| --- | --- |
| A colazione | Cerca tra 7.793 alimenti USDA, scansiona un codice a barre o leggi i valori da un’etichetta con OCR sul dispositivo. |
| A pranzo | Registra una porzione, copia un pasto o crea una ricetta. Il catalogo italiano incluso riconosce 330.709 barcode offline. |
| In palestra | Registra serie, ripetizioni, carichi e ripetizioni in riserva. Usa il timer di recupero e salva una routine. |
| A fine giornata | Rivedi calorie, macro, nutrienti, acqua e progressi. I valori mancanti restano distinti dallo zero. |

**Prova offline.** Apri **Diario → Pranzo → Aggiungi alimento**, cerca “pollo” e scegli il petto crudo USDA 171077. Con 180 g dovresti vedere 216 kcal e 40,5 g di proteine.

## Scegli l’edizione

| | Personale | Completa |
| --- | --- | --- |
| Progetto | `Forma.xcodeproj` | `Apple/FormaCompleta.xcodeproj` |
| Diario, allenamenti, scanner e OCR | Sì | Sì |
| Salute, widget e sincronizzazione iCloud | — | Facoltativi |
| Firma su dispositivo | Anche Personal Team per le prove | Team abilitato ai servizi Apple |

Serve iOS o iPadOS 18 o successivo. Su Mac apri il progetto in Xcode 16 o successivo e scegli lo schema **Forma**. La [release GitHub](https://github.com/GhostYT23/Forma/releases/latest) include l’edizione personale. **L’IPA richiede una firma Apple** prima di installarlo sul dispositivo. Per il simulatore usa lo ZIP dedicato. [Passaggi e aggiornamento del diario](Docs/GUIDA.md#installazione)

## Sviluppo e verifiche

- [App SwiftUI](App) e [FormaCore](Sources/FormaCore) separano interfaccia, persistenza SwiftData e logica testabile.
- [Architettura](Docs/ARCHITECTURE.md) · [Funzionalità e limiti](Docs/IMPLEMENTATION_STATUS.md) · [Test e prestazioni](Docs/VALIDATION.md)
- [Configurazione e test](CONTRIBUTING.md) · [GitHub Actions](https://github.com/GhostYT23/Forma/actions) · [Moduli per le segnalazioni](https://github.com/GhostYT23/Forma/issues/new/choose)

## Privacy e diritti

I dati del questionario usati per il calcolo restano in memoria. Il profilo conserva il nome facoltativo, l’obiettivo e i valori confermati. [Dati e privacy](Docs/PRIVACY.md) · [Sicurezza](SECURITY.md)

La [licenza MIT-NC personalizzata](LICENSE) consente di usare, modificare e distribuire il [materiale originale di Forma](COPYRIGHT.md) per scopi non commerciali. L’uso commerciale richiede un’autorizzazione scritta preventiva.

Il catalogo USDA è CC0 1.0. Il database derivato da Open Food Facts è ODbL 1.0 con contenuti DbCL 1.0. [Attribuzioni](THIRD_PARTY_NOTICES.md) · [Fonti e preparazione dei dati](Docs/DATA_SOURCES.md)
