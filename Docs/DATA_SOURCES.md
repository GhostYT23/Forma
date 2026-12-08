# Fonti, attribuzioni e licenze

Per il riepilogo delle licenze e delle attribuzioni dei dati inclusi, vedi [Third-party notices](../THIRD_PARTY_NOTICES.md). Le condizioni per il codice originale di Forma sono riportate separatamente in [Copyright](../COPYRIGHT.md).

## USDA FoodData Central

U.S. Department of Agriculture, Agricultural Research Service. FoodData Central — SR Legacy, April 2018.

- Documentazione e licenza: https://fdc.nal.usda.gov/api-guide/
- Download ufficiali: https://fdc.nal.usda.gov/download-datasets/
- Archivio usato: https://fdc.nal.usda.gov/fdc-datasets/FoodData_Central_sr_legacy_food_json_2018-04.zip
- CC0 1.0 / pubblico dominio secondo USDA. Nessuna chiave richiesta per questo download.
- 7.793 record, inclusi alcuni alimenti commerciali storici statunitensi. Non è un catalogo corrente dei supermercati italiani.
- Provenienza per record: ID FDC, URL, fonte, licenza, nome originale. `Docs/catalog_manifest.json` contiene hash SHA-256 di archivio e output. `Docs/nutrient_derivations.json` conserva il metodo di derivazione pubblicato per nutriente quando presente.
- 191 nomi italiani selezionati e un dizionario di sinonimi di ricerca. La traduzione dei nomi non modifica i valori.

Rigenera, senza scraping:

```sh
python3 Scripts/import_usda.py --archive /percorso/al/file-USDA.zip
# Oppure senza --archive: scarica l’archivio ufficiale.
```

La trasformazione seleziona ID nutrienti e verifica le unità. Non riempie campi mancanti. Vitamina A = RAE; E = alfa-tocoferolo; K = fillochinone; folati = folati totali. Biotina e iodio restano sconosciuti dove la fonte non li contiene. Le porzioni derivano dal gramWeight di ogni record. Carboidrati USDA per differenza includono fibra; energia kcal è preservata. Nessuna stima di resa/ritenzione di cottura.

## Open Food Facts

- API: https://openfoodfacts.github.io/openfoodfacts-server/api/
- Schema: https://openfoodfacts.github.io/documentation/docs/Product-Opener/schemas/schemas/product/
- Normalizzazione nutrienti: https://openfoodfacts.github.io/openfoodfacts-server/dev/explain-nutrition-data/
- Termini: https://world.openfoodfacts.org/terms-of-use
- Licenze: https://openfoodfacts.github.io/openfoodfacts-server/api/tutorials/license-be-on-the-legal-side/

Il catalogo commerciale offline è un database derivato da © Open Food Facts e dai suoi contributori. Le tabelle `Sources/FormaCore/Resources/off-it-*.tsv` sono distribuite secondo [Open Database License 1.0](https://opendatacommons.org/licenses/odbl/1-0/), i singoli contenuti secondo [Database Contents License 1.0](https://opendatacommons.org/licenses/dbcl/1-0/). Le immagini dei prodotti non sono incluse.

L’[export mondiale Open Food Facts](https://static.openfoodfacts.org/data/en.openfoodfacts.org.products.csv.gz) del 5 dicembre 2026 (SHA-256 `291e12a8fd5b40eb6ddb6b417bed7b542ed241a263b58077ae0d074d7cf7b663`) ha fornito **330.709 codici distinti** con nome e cifra di controllo valida. Il filtro include i prodotti contrassegnati come venduti in Italia e gli EAN-13 con prefisso GS1 da 800 a 839. Il prefisso identifica l’organizzazione che ha assegnato il codice. La selezione non misura la quota degli articoli effettivamente sugli scaffali.

Per rigenerare il catalogo dalla radice della repo:

```sh
python3 Scripts/import_commercial.py /percorso/en.openfoodfacts.org.products.csv.gz
```

La ricerca per codice consulta prima gli alimenti personali e la cache, poi il catalogo commerciale. Per i codici assenti o privi di valori nutrizionali prova l’API mondiale. Le ricerche online per nome mantengono il filtro Italia. I valori mancanti restano sconosciuti.

Lookup prodotto `/api/v3/product/{barcode}.json`; ricerca testuale `/cgi/search.pl` con filtro paese Italia. La documentazione distingue full-text legacy dalla ricerca strutturata v2: non si usa erroneamente `search_terms` come full-text v2.

Controllo client conservativo: minimo 7 s fra ricerche e 5 s fra lookup barcode; `Retry-After` in secondi o come data HTTP. Un 429 senza indicazioni attiva 60 s di attesa sul servizio remoto. Un 503 segnala indisponibilità del servizio e rispetta la sua eventuale attesa indicata. Un errore non cancella risultati locali. Cache query di 1 h in memoria; fino a 1.000 prodotti locali non preferiti, più i preferiti. Prodotti storici nel diario hanno snapshot separati.

Valori `_100g`: grammi per nutrienti massici, energia nelle chiavi specifiche kcal/kJ. Conversioni g→mg/µg esplicite. Non si usa `_unit`, che descrive l’unità d’immissione dell’autore. Non si equiparano automaticamente le vitamine A/E/K o i folati generici OFF alle forme specifiche USDA. Base 100 g/100 ml da verificare sull’etichetta prima dell’inserimento. Nessun dato generico viene usato per colmare micronutrienti mancanti di un prodotto commerciale.

L’app legge soltanto: nessuna scrittura, contributo o invio di foto a OFF. Prima di distribuire, configurare contatto reale nel User-Agent e completare gli adempimenti richiesti dal provider. L’export conserva fonte e licenza per record; verificare gli obblighi ODbL prima di distribuire pubblicamente database derivati.

## Altre fonti

- **CREA:** non importato. Il capitolato richiede verifica di licenza/autorizzazioni; nessuno scraping effettuato.
- **EFSA / LARN:** nessuna tabella incorporata; niente riferimenti di popolazione inventati. Prima versione con riferimenti manuali chiaramente etichettati.
- **USDA API live:** non integrata. Un’eventuale chiave futura deve stare su backend, non nel bundle iOS.
