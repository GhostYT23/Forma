# Fonti, attribuzioni e licenze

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

Database ODbL; contenuti individuali DbCL. Immagini con licenza distinta CC BY-SA: questa versione non scarica né redistribuisce immagini dei prodotti. Il pacchetto distribuito non include dati OFF reali; i payload sintetici nei test sono dichiarati fixture. I test live scaricano risposte in una directory temporanea esclusa dall’archivio.

Lookup prodotto `/api/v3/product/{barcode}.json`; ricerca testuale `/cgi/search.pl` con filtro paese Italia. La documentazione distingue full-text legacy dalla ricerca strutturata v2: non si usa erroneamente `search_terms` come full-text v2.

Controllo client conservativo: minimo 7 s fra ricerche e 5 s fra lookup barcode; `Retry-After` in secondi o come data HTTP. Un 429 senza indicazioni attiva 60 s di attesa sul servizio remoto. Un 503 segnala indisponibilità del servizio e rispetta la sua eventuale attesa indicata. Un errore non cancella risultati locali. Cache query di 1 h in memoria; fino a 1.000 prodotti locali non preferiti, più i preferiti. Prodotti storici nel diario hanno snapshot separati.

Valori `_100g`: grammi per nutrienti massici, energia nelle chiavi specifiche kcal/kJ. Conversioni g→mg/µg esplicite. Non si usa `_unit`, che descrive l’unità d’immissione dell’autore. Non si equiparano automaticamente le vitamine A/E/K o i folati generici OFF alle forme specifiche USDA. Base 100 g/100 ml da verificare sull’etichetta prima dell’inserimento. Nessun dato generico viene usato per colmare micronutrienti mancanti di un prodotto commerciale.

L’app legge soltanto: nessuna scrittura, contributo o invio di foto a OFF. Prima di distribuire, configurare contatto reale nel User-Agent e completare gli adempimenti richiesti dal provider. L’export conserva fonte e licenza per record; verificare gli obblighi ODbL prima di distribuire pubblicamente database derivati.

## Altre fonti

- **CREA:** non importato. Il capitolato richiede verifica di licenza/autorizzazioni; nessuno scraping effettuato.
- **EFSA / LARN:** nessuna tabella incorporata; niente riferimenti di popolazione inventati. Prima versione con riferimenti manuali chiaramente etichettati.
- **USDA API live:** non integrata. Un’eventuale chiave futura deve stare su backend, non nel bundle iOS.
