# Iniziare con Forma

[Installazione](#installazione) · [Primo avvio](#primo-avvio) · [Metodo di calcolo](#metodo-di-calcolo) · [Domande frequenti](#domande-frequenti)

## Installazione

Forma richiede iOS o iPadOS 18 o successivo. Nella [release GitHub](https://github.com/GhostYT23/Forma/releases/latest) trovi i pacchetti dell’edizione personale. Per le condizioni del progetto consulta [licenza MIT-NC](../LICENSE) e [dati di terzi](../THIRD_PARTY_NOTICES.md).

| File | Destinazione |
| --- | --- |
| `Forma-…-unsigned.ipa` | iPhone o iPad. Richiede firma Apple e profilo compatibile. Scaricare l’IPA da Safari da solo non installa l’app. |
| `Forma-…-simulator.zip` | Simulator di Xcode su Mac. Estrai e trascina Forma.app sul dispositivo simulato. |
| `SHA256SUMS.txt` | Impronte dei pacchetti. Per verificarli esegui `shasum -a 256 -c SHA256SUMS.txt` nella cartella che contiene tutti e tre i file. |
| `Source code (zip)` | Sorgenti e progetti Xcode per entrambe le configurazioni. |

### Da Xcode su dispositivo

1. Apri **Forma.xcodeproj** dalla radice con Xcode 16 o successivo, compatibile con il tuo dispositivo. Scegli lo schema **Forma**.
2. In **Xcode → Settings → Accounts** aggiungi il tuo Apple Account. Nel target **Forma → Signing & Capabilities** scegli il tuo team e **Automatically manage signing**. Puoi usare un Personal Team per prove personali. Se necessario, imposta un Bundle Identifier univoco.
3. Collega l’iPhone o iPad, autorizza il Mac e seleziona il dispositivo. Se richiesto, attiva la modalità sviluppatore seguendo le istruzioni di iOS. Premi **⌘R**. Con una firma temporanea dovrai ripetere l’operazione alla scadenza.

**Se hai già un diario**, mantieni il team, il Bundle Identifier precedente e l’app installata. Il valore predefinito è `it.giacomo.Forma`. Disinstallare l’app elimina l’archivio locale. Prima di fare prove esporta una copia in JSON e proteggila. Forma attualmente non offre un comando di reimportazione JSON.

### Edizione completa

Il progetto **Apple/FormaCompleta.xcodeproj** comprende widget, Salute, sincronizzazione iCloud e test UI. Entrambi gli schemi si chiamano Forma. Per la versione completa segui la [configurazione Apple](../CONTRIBUTING.md#configurazione-apple).

## Primo avvio

Puoi inserire un nome o un soprannome per il saluto in **Oggi**. Puoi anche lasciare il campo vuoto.

**Crea il mio piano** propone tre passaggi.

1. Scegli se mantenere, ridurre o aumentare il peso e indica quanto ti muovi durante una settimana normale, tenendo conto anche del lavoro.
2. Inserisci età in anni, altezza in centimetri, peso in chilogrammi e il coefficiente della formula. Il peso accetta anche la virgola. Questi dati servono solo per la stima.
3. Controlla il mantenimento stimato, le calorie proposte e i grammi di proteine, carboidrati e grassi. Puoi cambiare i valori, scegliere una ripartizione e usare **Calcola i macro dalle calorie**. Per salvare, tocca **Inizia con Forma**.

**Ho già un piano** ti permette di saltare la stima. Scrivi le calorie e i grammi che conosci, oppure indica le calorie, scegli la ripartizione e tocca **Calcola i macro dalle calorie**. Controlla anche fibre e acqua. Se cambi le calorie, il calcolo dei macro va richiesto di nuovo per evitare di sovrascrivere valori manuali.

In **Oggi → Impostazioni** apri **Profilo e obiettivi** per modifiche dirette oppure **Ricalcola obiettivi** per rifare il questionario. Il nuovo piano si applica al salvataggio. Gli obiettivi assegnati a una data specifica continuano ad avere precedenza. Gli altri giorni, anche passati, usano i riferimenti generali correnti.

## Metodo di calcolo

La stima è orientativa e destinata ad adulti dai 19 ai 78 anni. In gravidanza, allattamento, in presenza di disturbi alimentari, esigenze cliniche o per chi è in crescita, rivolgiti a un professionista. Il percorso manuale consente di riportare obiettivi concordati senza inserire misure fisiche.

Forma usa la formula semplificata di [Mifflin e colleghi, 1990](https://pubmed.ncbi.nlm.nih.gov/2305711/) per l’energia a riposo, espressa in kcal al giorno.

```text
10 × peso (kg) + 6,25 × altezza (cm) − 5 × età (anni) + coefficiente
```

I coefficienti dell’equazione sono −161 per la variante femminile e +5 per quella maschile. Se le due opzioni non rappresentano le tue esigenze, scegli il piano manuale.

L’app stima il mantenimento moltiplicando il valore a riposo per 1,2, 1,375, 1,55 o 1,725 in ordine di attività crescente. Poi applica la variazione scelta e arrotonda alle 10 kcal. Questi fattori, variazioni e ripartizioni sono ipotesi modificabili del progetto, separate dalla formula pubblicata.

| Obiettivo | Variazione | Proteine | Carboidrati | Grassi |
| --- | ---: | ---: | ---: | ---: |
| Mantenere | 0% | 20% | 50% | 30% |
| Ridurre | −10% | 25% | 45% | 30% |
| Aumentare | +5% | 20% | 55% | 25% |

Le percentuali si riferiscono all’energia. Forma usa 4 kcal/g per proteine e carboidrati e 9 kcal/g per i grassi. Arrotonda al grammo. Ad esempio, con 2.000 kcal e ripartizione bilanciata ottieni 100 g di proteine, 250 g di carboidrati e 67 g di grassi. L’arrotondamento porta il totale a 2.003 kcal. Le fibre e l’acqua partono da esempi modificabili di 25 g e 2.000 ml o dai valori già registrati.

**Limiti della stima automatica.** L’app accetta 120–230 cm e 35–250 kg, con indice di massa corporea da 18,5 a meno di 40. Non propone riduzioni con indice inferiore a 20 né aumenti da 30 in su. Scarta risultati sotto il dispendio a riposo, sotto 1.500 o sopra 4.500 kcal. Questi controlli delimitano il calcolatore e non garantiscono l’adeguatezza del piano individuale. L’app non somma le calorie degli allenamenti o di Salute al piano.

## Domande frequenti

**Come provo il diario senza rete?** Apri **Diario → Pranzo → Aggiungi alimento**, cerca “pollo” e scegli il petto crudo USDA 171077. Con 180 g dovresti vedere 216 kcal e 40,5 g di proteine. Salva e riapri il diario.

**Perché mancano alcuni nutrienti?** I valori assenti nelle fonti restano sconosciuti. I carboidrati USDA generalmente includono le fibre, quelli sulle etichette UE generalmente le escludono. Un totale misto può riflettere entrambe le convenzioni. Verifica barcode, unità e valori OCR sulla confezione.

**Non vedo Salute o il widget.** Queste integrazioni appartengono all’edizione completa. Con iCloud attivo e modifiche concorrenti, Forma chiede quale archivio completo tenere. Prima di scegliere, verifica il dispositivo e conserva una copia locale.

**Posso segnalare un problema?** Usa [Assistenza](../.github/SUPPORT.md) con esempi inventati. Evita screenshot del diario, dati sanitari e backup.
