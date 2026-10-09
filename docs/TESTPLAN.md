# Piano di test manuale — Mac mini, MacBook e ambienti multi-ente

**Italiano** · [English](TESTPLAN.en.md)

**Utilizzare esclusivamente atti fittizi o di prova con un account autorizzato dall'ente.** Non allegare documenti o catture di rete alle Issues.

| Scenario | Mac mini | MacBook |
| --- | --- | --- |
| Compilazione/installazione con `bash ./install.sh` | Non ripetuta dal repository Git | Da provare |
| Il browser apre l'app mediante `halley://` | Già superato | Da provare |
| Modifica, salvataggio, chiusura; testo persistente in Halley | Già superato | Da provare |
| Apertura e chiusura senza modifiche; ripresa del gestionale | Già superato | Da provare |
| Word già aperto con documenti non correlati | Da provare | Da provare |
| Invio manuale dopo errore del monitor | Già superato | Da provare |
| Interruzione temporanea di Internet durante l'invio | Da provare | Da provare |
| Chiusura di Word senza salvare le modifiche | Da provare | Da provare |
| Richieste ripetute o documenti simultanei | Da provare | Da provare |
| Riavvio dell'app con operazione in sospeso | Da provare | Da provare |

Per ogni test annotare **versione macOS, versione Word, commit SHA di HalleyMac, browser, eventi diagnostici anonimizzati ed esito**. Verificare il contenuto dei documenti nel gestionale sia con modifiche sia senza. Testare il recupero solo con documenti fittizi.

**Limite noto:** la gestione di modifiche simultanee richiede ulteriori sviluppi. Non presumere che la 0.4.6 Beta supporti più documenti in sospeso.
