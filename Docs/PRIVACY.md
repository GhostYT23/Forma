# Dati e privacy

Forma funziona senza account Forma e senza un server del progetto che raccolga i diari. Non integra SDK pubblicitari o di analisi del comportamento.

## Dati sul dispositivo

- Il questionario usa età, altezza, peso, coefficiente e attività in memoria per la stima. Conserva nel profilo solo il nome facoltativo, l’obiettivo scelto e i valori confermati. Non crea pesate nello storico.
- Il diario SwiftData può contenere alimenti, ricette, acqua, preferiti, misurazioni inserite separatamente, allenamenti e impostazioni. Il backup del dispositivo dipende dalle impostazioni Apple.
- La fotocamera serve alla scansione. Vision elabora le etichette sul dispositivo. Verifica sempre l’anteprima prima del salvataggio.

## Connessioni e servizi facoltativi

- Il catalogo USDA e l’indice di barcode italiano sono inclusi. La ricerca commerciale online e la ricerca di codici mancanti possono inviare testo o barcode a [Open Food Facts](https://world.openfoodfacts.org/privacy). Il servizio riceve anche informazioni di rete come l’indirizzo IP. Il piano e il diario non fanno parte delle richieste.
- Nell’edizione completa puoi attivare iCloud. Forma invia un archivio al database CloudKit privato del tuo account Apple e mantiene una copia locale di confronto. Un conflitto può richiedere di scegliere quale archivio mantenere.
- Sempre nell’edizione completa, Salute fornisce su richiesta il riepilogo autorizzato di passi, energia attiva e peso del giorno. Il widget legge un riepilogo condiviso di energia e acqua con gli obiettivi. Può essere visibile a chi guarda il dispositivo.
- I collegamenti di assistenza aprono GitHub. Nessun diario è allegato automaticamente. Le issue sono pubbliche.

## Esportazione e cancellazione

In **Oggi → Impostazioni → Dati** puoi esportare l’archivio in JSON. Il file è leggibile da chiunque ne abbia accesso. Conservalo in una posizione protetta. L’importazione del JSON dall’app non è disponibile.

**Cancella i dati su questo dispositivo** richiede la conferma scritta ELIMINA. L’operazione riguarda i dati locali. Esportazioni, backup del dispositivo e copie già presenti su iCloud vanno gestiti separatamente. Disattivare la sincronizzazione non cancella la copia remota. Puoi revocare i permessi di Salute e fotocamera dalle impostazioni Apple.

Per problemi di riservatezza consulta [Sicurezza](../SECURITY.md).
