# Piano di test manuale — Mac mini, MacBook e ambienti multi-ente

### Verifica finiture Build 16

- DMG (600 × 400 pt): il titolo «HalleyMac» deve essere centrato e usare un font geometrico; freccia senza poligoni visibili; testi «HalleyMac» e «Applications» leggibili sulle aree chiare discrete, senza cambiare l'atmosfera spaziale.
- About (700 × 420 pt): il soggetto della cometa deve apparire senza riquadro quadrato, su fondale spaziale continuo. Controllare sfumature, scie, centratura e leggibilità in Chiaro/Scuro; la cometa resta statica.
- Verificare con un documento fittizio autorizzato che apertura Word e invio Halley non siano cambiati.

### Collaudo estetico 0.5.0 — nuova finestra Informazioni e DMG

- **Informazioni:** pannello testo a sinistra, cometa originale immersa in nebulosa blu/viola con stelle a destra; finestra 700 × 420 pt, niente riflessi o cornici quadrate intorno alla cometa.
- **Immagine statica:** la cometa deve restare ferma, di dimensione media, interamente visibile e centrata nella metà destra. Non devono esserci animazioni.
- **Aspetto:** Automatico/Chiaro/Scuro deve interessare SOLO il pannello testo, senza alterare la scena spaziale e la leggibilità. Verificare il pulsante GitHub e che versione/build provengano da Info.plist.
- **DMG:** scaricare l'artifact «HalleyMac-0.5.0-beta-installer-arm64», estrarre lo ZIP di GitHub, aprire il file .dmg. La finestra Finder deve essere compatta, circa 600 × 400 pt, con sfondo spaziale blu/viola, titolo «HalleyMac», icone HalleyMac e Applicazioni ai lati, una freccia arrotondata centrale e nessuna scritta nel footer.
- Trascinare HalleyMac in Applicazioni, smontare il volume, avviare l'app e verificare il protocollo `halley://` con un documento fittizio. L'app è firmata ad-hoc e **non notarizzata**; Gatekeeper può chiedere l'approvazione nelle impostazioni Privacy e sicurezza. Non disattivare Gatekeeper globalmente.
- I test CI confermano la build e il montaggio del DMG, **non** la resa effettiva della finestra Finder sul Mac dell'utente.


### Correzioni UI richieste in anteprima

- Verificare che l'icona principale (Finder e «Informazioni») coincida con il concept cometa blu/viola approvato: immagine originale nel file `Assets/AppIconApproved_1024.webp` (sorgente 1024 px di alta qualità con controllo SHA-256), non il precedente disegno procedurale.
- Verificare che il simbolo monocromatico coincida con la reference dell'utente (testa tonda e due scie curve), resti nitido in Retina e si adatti alle modalità chiara/scura.
- Aprire «Informazioni», Impostazioni e menu a tendina: sfondo **bianco in modalità Chiaro**, sfondo scuro e testi leggibili in **Scuro**, colori nativi con **Automatico**.
- Con Word e gli invii Halley completamente fermi, aprire Impostazioni → «Elimina tutto…»: primo avviso, secondo avviso con digitazione esatta `ELIMINA`; la cartella completa dei documenti è **spostata nel Cestino** e poi ricreata.
- Verificare che «Elimina tutto…» rimanga impossibile con Word aperto o una richiesta Halley pendente. Una conferma annullata non deve eliminare alcun file.
- Verificare che la pulizia automatica e «Pulisci documenti già inviati» **continuino a proteggere** le sessioni non verificate.

### Aspetto: test manuale Build 13
1. In **Impostazioni → Aspetto**, verificare **Automatico (come macOS)** come valore predefinito.
2. Scegliere **Scuro** mentre Informazioni e Impostazioni sono aperte: sfondo, testo, popup e menu devono aggiornarsi subito, senza chiudere le finestre.
3. Scegliere **Chiaro** su macOS scuro: le finestre devono essere bianche e il menu leggibile.
4. Tornare su **Automatico**, quindi cambiare l'aspetto nelle Impostazioni di Sistema di macOS mentre HalleyMac è aperta: menu e finestre devono seguire il sistema.
5. Riavviare HalleyMac e verificare che la scelta resti memorizzata. Controllare che l'icona template della barra menu mantenga la sua resa corretta.
6. Ripetere almeno una prova Word / Halley per escludere regressioni; nessuna modifica prevista al protocollo.

## Collaudo 0.5.0 Beta — prima del merge

La build di anteprima è su `feature/0.5-ui`. **Non usare atti reali per il primo test.**

1. Verificare l'icona della cometa in Applicazioni e quella monocromatica nella barra menu, su macOS chiaro/scuro. HalleyMac è un'app `LSUIElement`: non appare normalmente nel Dock.
2. Aprire **Informazioni su HalleyMac**: versione 0.5.0 Beta, build 12, Andrea Oregioni, @tiertoast e link GitHub.
3. Aprire **Impostazioni**: scegliere 1 / 7 / 30 giorni / Mai; chiudere e riaprire la finestra e l'app per verificare la persistenza.
4. Aprire la cartella documenti temporanei e verificare che le copie della 0.4.6 siano presenti.
5. Con un testo di prova autorizzato, verificare `halley://`, apertura Word, salvataggio, chiusura, invio automatico e contenuto salvato nel gestionale.
6. Verificare il comportamento con Word aperto: **Pulisci documenti già inviati** deve chiedere di chiudere Word.
7. Chiudere Word; dopo un upload HTTP OK, verificare che la pulizia manuale chieda conferma e rimuova soltanto la sessione inviata, non le copie legacy.
8. Simulare un errore di invio con documento fittizio: l'RTF deve restare disponibile e non eliminabile.
9. Verificare l'avviso **Esci da HalleyMac** mentre un documento è ancora in modifica.
10. Ripetere il percorso base su due ambienti Halley distinti, uno alla volta.

La pulizia automatica usa 7 giorni per impostazione predefinita. I test offline verificano la soglia temporale e l'integrità SHA-256; non è necessario attendere sette giorni per il test iniziale. Non allegare RTF, credenziali o log di rete alle Issues.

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
