# Third-party data and notices

The restrictions on [Forma's original project materials](COPYRIGHT.md) do not apply to the datasets below. The two bundled catalogues are maintained separately.

## USDA FoodData Central

The offline food catalogue is derived from **U.S. Department of Agriculture, Agricultural Research Service, FoodData Central, SR Legacy (April 2018)**. USDA releases these data under [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/). Forma selects nutrient fields and adds Italian names and search synonyms; the imported nutrient values retain their dataset provenance.

See the [official USDA licensing statement](https://fdc.nal.usda.gov/api-guide/) and [catalogue sources and import instructions](Docs/DATA_SOURCES.md#usda-fooddata-central).

## Open Food Facts

The bundled commercial barcode index is a derivative of **Open Food Facts and its contributors**. The derived database is available under the [Open Database License 1.0](https://opendatacommons.org/licenses/odbl/1-0/); its individual database contents are covered by the [Database Contents License 1.0](https://opendatacommons.org/licenses/dbcl/1-0/). No product photographs are bundled.

- [Derived database files](Sources/FormaCore/Resources): `off-it-*.tsv`.
- [Source export, selection criteria, checksum and regeneration steps](Docs/DATA_SOURCES.md#open-food-facts).
- [Open Food Facts licensing guidance](https://openfoodfacts.github.io/openfoodfacts-server/api/tutorials/license-be-on-the-legal-side/) and [terms of use](https://world.openfoodfacts.org/terms-of-use) also apply to use of the optional online service.
