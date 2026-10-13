# Piano di verifica e regressione — HalleyMac

## Collaudo storico della 0.6.0 Beta · Build 20 (pubblicata il 13 ottobre 2026)

**Release pubblicata:** l'autore ha confermato i collaudi su Mac mini, inclusa la Build 20 installata dal DMG, notifica silenziosa e dialoghi finali. La checklist seguente resta una procedura di regressione ripetibile per gli aggiornamenti futuri. Per test di guasto ancora aperti, vedere la [roadmap 0.6.x](ROADMAP.md).

1. Dal branch `release/0.6.0-beta-build20`, chiudi gli altri HalleyMac e salva tutte le modifiche Word. Esegui i tre test offline:
   ```bash
   xcrun swiftc HalleyCore.swift HalleyProtectedOperation.swift Tests/ProtectedOperationTests.swift -o /tmp/halley-protected-tests
   /tmp/halley-protected-tests
   xcrun swiftc HalleyCore.swift HalleyProtectedOperation.swift HalleyDocumentStore.swift Tests/CoreTests.swift -o /tmp/halley-core-tests
   /tmp/halley-core-tests
   xcrun swiftc HalleyCore.swift HalleySessionRegistry.swift Tests/ConcurrentSessionTests.swift -o /tmp/halley-session-tests
   /tmp/halley-session-tests
   bash ./build.sh
   ```
2. Verifica il bundle con `plutil -lint`, `codesign --verify --deep --strict`, `file`, `otool -l`. Attesi **CFBundleShortVersionString=0.6.0**, **CFBundleVersion=20**, architettura **arm64**, binario `LC_BUILD_VERSION minos 12.0`. Controlla che `LICENSE` e `NOTICE` siano inclusi.
3. Genera il DMG `bash ./scripts/build_dmg.sh artifacts`. Deve produrre `artifacts/HalleyMac-0.6.0-beta-build20-arm64.dmg` e `artifacts/DMG_SHA256SUMS.txt`. Il comando rifiuta versioni diverse o output preesistente, verifica montaggio, contenuto, layout Finder e target macOS.
4. Dentro `artifacts`, controlla `shasum -a 256 -c DMG_SHA256SUMS.txt`; monta **questo DMG**, trascina la nuova app in `/Applications` (solo dopo aver chiuso la precedente) e riavviala dalla cartella Applicazioni.
5. Verifica finestra **Informazioni**, versione **0.6.0 Beta · Build 20**, cometa, Impostazioni, VoiceOver di base e assenza di regressioni in icona, firma, permessi Automazione Word e Portachiavi.
6. Con documenti fittizi autorizzati, esegui un invio a documento singolo, poi tre modifiche contemporanee chiuse fuori ordine: tutte devono arrivare ai rispettivi atti, con notifiche silenziose in caso di HTTP `200 + OK` e nessun avviso di errore.
**Ultima rifinitura finestre (da verificare visivamente):** titolo «Documenti in lavorazione» e tre paragrafi brevi nel dialogo di uscita; «Invio manuale a Halley», due paragrafi e pulsanti «Verifica e invia» / «Annulla» nella conferma di recupero. Controllare in tema Chiaro e Scuro che il testo non venga troncato; annullando non deve partire nessun invio e la conferma deve continuare a richiedere le due verifiche Word CLOSED.

7. Test di recupero: apri e salva un documento fittizio **senza chiudere Word**, esci da HalleyMac, riavvia. Controlla `Copie da verificare dopo riavvio → Invio manuale`. Chiudi Word, completa manualmente e verifica sia l'atto sia l'uscita dallo stato di attesa del tab Halley. **Nessun popup positivo di debugging**, solo notifica macOS (se abilitata).
8. Verifica che la versione precedente [0.5.2 Build 19](https://github.com/tiertoast/HalleyMac/releases/tag/v0.5.2-beta) rimanga scaricabile e che le copie RTF protette preesistenti non siano eliminate dalla sostituzione.
9. Se uno dei controlli fallisce, **non** creare tag `v0.6.0-beta`, non aggiornare la Release pubblica e annota il problema. Non eseguire GitHub Actions; i workflow rimangono manuali.

**Limiti Beta da esplicitare nel rilascio:** Guasto di rete durante la POST, permesso Portachiavi negato, sessione remota scaduta e due tenant in contemporanea non sono ancora collaudati. Un ACK HTTP non prova tutte le elaborazioni applicative successive. Non usare documenti amministrativi reali per prove distruttive o di rete.



## 0.6.0 — Ripresa manuale originale tramite Portachiavi (test storico della Build 20)

**Obiettivo:** se HalleyMac viene chiuso mentre Word ha uno o più documenti in modifica, Halley web rimane in attesa. Il recupero di RTF locali da solo non conclude l'operazione. Per le nuove sessioni di questa tranche, l'app conserva **host e nrec** nel Portachiavi macOS e permette **un solo completamento manuale** quando nessuna POST documento risulta tentata.

**Non valido per le due vecchie copie** create prima di questo codice: mancano i dati di collegamento nel Portachiavi. Non tentare invii artificiali né riutilizzare un nrec dedotto dai log.

### Test offline / compilazione
```bash
xcrun swiftc HalleyCore.swift HalleyProtectedOperation.swift Tests/ProtectedOperationTests.swift -o /tmp/halley-protected-tests
/tmp/halley-protected-tests
xcrun swiftc HalleyCore.swift HalleyProtectedOperation.swift HalleyDocumentStore.swift Tests/CoreTests.swift -o /tmp/halley-core-tests
/tmp/halley-core-tests
xcrun swiftc HalleyCore.swift HalleySessionRegistry.swift Tests/ConcurrentSessionTests.swift -o /tmp/halley-session-tests
/tmp/halley-session-tests
bash ./build.sh
```

### Test Mac mini con due atti fittizi NUOVI (in attesa)
1. Compila e installa il branch `feature/0.6.0-resumable-operation`. Chiudi HalleyMac e Word solo dopo aver salvato qualsiasi documento personale; verifica che la nuova versione venga effettivamente avviata. Se macOS chiede l'accesso al Portachiavi, approva soltanto la richiesta dell'applicazione che hai appena compilato; segnala qualsiasi errore senza screenshot con dati dell'ente.
2. In due schede Halley autorizzate apri **due nuove «Modifica testo»**. Modifica e salva ciascun RTF, **lascialo aperto in Word**. Halley web resta in attesa.
3. Esci da HalleyMac dalla cometa: il nuovo avviso deve spiegare che il portale puo' restare in attesa e consiglia di completare prima la modifica. Se scegli «Esci comunque», riapri subito HalleyMac, senza cambiare i due tab.
4. Nel menu «Copie da verificare dopo riavvio» le **due nuove copie** devono avere «Invio manuale». Le copie vecchie senza metadati o con invio incerto **NON** devono mostrare questa azione.
5. Prova il comando **mentre Word tiene aperto uno dei file**: deve rifiutare l'invio, senza POST. Poi **salva e chiudi** entrambi i documenti Word.
6. Completa manualmente **la prima operazione originale**, confermando l'azione. Il codice interroga Word due volte per verificare CLOSED. Attendere la risposta HTTP **200 + OK**, poi verificare **nel tab Halley originale** che l'attesa termini e che compaiano esattamente le modifiche del primo atto.
7. Ripeti per il secondo documento. Dopo un ACK, la copia deve uscire dall'elenco di recupero, mentre la copia locale potra' rimanere disponibile secondo le regole di pulizia già esistenti. Nessuna duplicazione o scambio di atti.
8. Chiudi/riapri HalleyMac di nuovo: nessuno dei due atti gia' confermati deve presentare la voce «Completa invio originale». Se il tab non si sblocca anche con HTTP OK, annotare il comportamento e **non assumere** che il recupero del portale sia stato dimostrato.
9. Ripeti con due tenant autorizzati distinti **solo se disponibili**. Non divulgare host reali, nrec, RTF, screenshot di atti o contenuto del Portachiavi.

**Esito riportato dall'autore (13/10/2026):** test della nuova ripresa dell'operazione originale completato correttamente su Mac mini. Richiesta modifica UX: usare la voce «Invio manuale» e, dopo HTTP 200 + OK, **solo la notifica nativa silenziosa** esistente; nessun popup informativo di debug. Gli errori e gli esiti incerti mantengono gli avvisi. Questa modifica di interfaccia richiede una breve verifica dopo la ricompilazione.

### Collaudo del flusso e controlli ancora necessari
- [ ] Permesso Portachiavi negato/non disponibile: nessun invio deve partire, copia protetta.
- [ ] Interrompere la rete durante una POST di prova: al riavvio la sessione deve essere **attempted/uncertain**, **senza** pulsante di ritrasmissione. Verificare prima Halley; non riprovare alla cieca.
- [ ] Arresto anomalo subito dopo la registrazione `attempted`: mai un secondo invio, anche quando il server non ha ricevuto nulla.
- [ ] Sessione web scaduta: verificare cosa fa Halley dopo HTTP 200 + OK; la risposta di trasporto da sola non prova l'aggiornamento del tab.
- [ ] Il nuovo sistema non riprende invii gia' tentati e non ripristina automaticamente Word/il browser.

**Questa sezione descrive test eseguiti prima della pubblicazione 0.6.0 Beta Build 20.** Le prove di guasto ancora indicate non sono da considerare superate per effetto della pubblicazione.


## 0.6.0 — Recupero sicuro delle copie dopo riavvio (test storico)

**Ambito:** rendere nuovamente accessibili i file RTF protetti, non riprendere automaticamente il caricamento interrotto. Il manifest locale non contiene l'host, il numero `nrec` o le istruzioni di invio: **non è possibile effettuare una POST di recupero sicura dopo il riavvio**. Non sperimentare su atti amministrativi reali.

1. Eseguire i test offline completi: `xcrun swiftc HalleyCore.swift HalleyProtectedOperation.swift HalleyDocumentStore.swift Tests/CoreTests.swift -o /tmp/halley-core-tests && /tmp/halley-core-tests` (seguire gli script di test locali se richiedono link a CryptoKit); i nuovi assert verificano **pending, uncertain, cartelle senza manifest, esclusione di sessioni attive e file simbolici**.
2. Compilare e installare dal branch `feature/0.6.0-restart-recovery`; chiudere prima ogni altra istanza HalleyMac e verificare che la 0.5.2 pubblicata non venga modificata sul repository.
3. Con **due documenti fittizi** diversi in Word, salvare le modifiche ma **non chiudere i documenti**. Esci da HalleyMac dalla cometa accettando l'avviso di operazioni pendenti. Riapri HalleyMac.
4. Nel menu deve comparire **«Copie da verificare dopo riavvio»** con le due copie pertinenti (possono esserci altre copie storiche). Ogni voce deve aprire una cartella contenente `DocumentoHalley.RTF`; controllare le modifiche con Word. Nessun invio automatico deve partire in fase di riapertura dell'app.
5. La voce **«Come recuperare senza invii duplicati…»** deve spiegare che bisogna prima verificare l'atto sul portale e, se necessario, riaprire una nuova «Modifica testo» e trasferire le modifiche nella **nuova** sessione. Una copia precedente **non** va caricata verso un atto diverso.
6. Verificare che le copie delle sessioni ancora attive NON compaiano anche fra quelle da recuperare. Documenti con manifest confermato non devono comparire; sessioni incerte o prive di manifest devono rimanere accessibili (testabili offline senza provocare upload).
7. Riavviare più volte: il menu non deve cancellare file, modificare stati o creare invii. Controllare l'accesso dalla cartella generale dei documenti temporanei.

**Limitazione intenzionale:** al riavvio non esiste un token/istruzione di rete persistente per reinviare automaticamente lo stesso RTF. Se il documento è stato già ricevuto da Halley, non ripetere il POST senza verifica. Il completamento end-to-end del recupero deve essere provato con atti fittizi e autorizzati.


## 0.6.0 — Controller multi-documento (regressioni e test residui)

**Non pubblicato.** Questa tranche è stata compilata, installata e collaudata sul Mac mini per l'editing simultaneo di tre documenti. È stato inoltre superato il test di chiusura forzata di Word con due copie recuperate e inviate manualmente. Restano da collaudare perdita di rete/POST incerto, riavvio di HalleyMac e permessi di Automazione negati. Usare esclusivamente documenti fittizi e ambienti autorizzati.

1. Compilare il branch sperimentale con `bash ./build.sh` e avviare soltanto la build di test dopo aver chiuso HalleyMac ufficiale. Verificare i test offline:
   ```bash
   xcrun swiftc HalleyCore.swift HalleySessionRegistry.swift Tests/ConcurrentSessionTests.swift -o /tmp/halley-session-tests
   /tmp/halley-session-tests
   ```
2. Regressione: aprire un solo RTF da `halley://`, modificare, salvare e chiudere. Confermare un solo POST verso il tenant giusto e la notifica di successo solo dopo HTTP `200` + `OK`.
3. Aprire **due atti distinti dello stesso tenant** e chiudere prima il secondo: entrambi devono raggiungere il rispettivo atto, senza scambi di file o duplicazione di invii.
4. Aprire **tre atti** (ove possibile anche da due tenant autorizzati), chiuderli in ordine diverso da quello di apertura; la **quarta richiesta** deve essere bloccata con messaggio esplicito e nessuna POST di apertura.
5. Ripetere con **invio automatico disattivato** e controllare le voci per-documento del menu. Eseguire l'invio manuale soltanto dopo aver salvato e chiuso la copia corrispondente.
6. Tentare due aperture dello stesso atto: la seconda deve essere rifiutata e non può sovrascrivere la sessione già attiva.
7. Simulare Word terminato o permesso Automazione negato: ogni documento interessato deve restare recuperabile localmente; le altre sessioni non devono essere cancellate né inviate senza conferma OPEN -> CLOSED e due letture stabili.
   - [x] Word terminato forzatamente con **due documenti Halley**: ottenuti due avvisi indipendenti, file locali protetti, invio manuale di entrambi riuscito (13/10/2026).
   - [ ] Revoca del permesso Automazione e relativi recuperi per sessione ancora da verificare.
8. Simulare un timeout di rete o una risposta non confermata: marcare **incerto**, conservare il file, **non** proporre un secondo POST automatico. Verificare sul portale prima di utilizzare «Libera sessione».
9. Verificare che pulizia, uscita, notifiche e registro diagnostico rimangano coerenti con più documenti; nessun URL, nome atto o `nrec` nei log e nel menu. Annotare separatamente il messaggio **«HPlugin_2 non risponde»** del portale, senza attribuirne la risoluzione al supporto multi-documento.

### Regressione 13 ottobre 2026 — Word -1700 durante tre chiusure

- **Prova eseguita:** tre documenti aperti, modifica e chiusura fuori ordine ripetuta due volte. Una prova ha prodotto un errore AppleScript **-1700** su una sessione; l'autore ha confermato il recupero tramite invio manuale, senza perdita del documento.
- **Quarta richiesta:** rifiutata correttamente. **Duplicati:** il portale Halley impedisce la seconda modifica dello stesso atto; il blocco interno di HalleyMac non è stato ancora verificato con una seconda invocazione effettiva.
- **Mitigazione in revisione:** `WordStatus.applescript` non converte il percorso nella sessione Word e non restituisce CLOSED se un documento è illeggibile; il controller ritenta gli errori **-1700/-1712** fino a quattro volte, senza inviare nulla durante il retry, poi passa al recupero manuale della sola sessione.
- [x] Ricompilata e installata la revisione correttiva; ripetute numerose sequenze di salvataggio e chiusura con ordini variabili, inclusi casi rapidi o quasi simultanei: invii riusciti, -1700 non riprodotto.
- [x] Prove con documenti Word estranei aperti e ordini di chiusura variabili: errore -1700 non riprodotto. La garanzia di non inviare in presenza di un percorso illeggibile rimane una proprietà progettuale da verificare tramite simulazione controllata.
- [ ] Verificare che -1743 (permesso Automazione negato) mantenga il messaggio immediato e che un errore del documento A non interrompa il monitor dei documenti B/C.

**Blocco al merge della PR controller e al rilascio:** prima verificare interruzione rete/POST incerto, permessi Automazione negati, recupero dopo riavvio e isolamento tra due tenant. La chiusura forzata di Word con due sessioni e recupero manuale è stata superata. Il flusso principale con tre documenti ha superato il collaudo sul Mac; non basta ancora per dichiarare stabile la 0.6.0. Nessuna GitHub Action automatica o nuovo DMG in questa fase.


## Sviluppo 0.6.0 — prima tranche, test del registro sessioni

Il registro `HalleySessionRegistry.swift` è indipendente da AppKit e **non è ancora collegato al flusso Word/Halley**; il comportamento della 0.5.2 distribuita rimane invariato.

Eseguire i test offline su un Mac con Swift:

```bash
xcrun swiftc HalleyCore.swift HalleySessionRegistry.swift Tests/ConcurrentSessionTests.swift -o /tmp/halley-session-tests
/tmp/halley-session-tests
```

I test coprono tre sessioni contemporanee, rifiuto della quarta, invocazioni duplicate, stesso numero `nrec` in host distinti, conflitti sullo stesso documento, ordine di chiusura indipendente, transizioni non valide e divieto di nuovo invio dopo un esito incerto.

Compilare anche l'app con `bash ./build.sh` e ripetere la normale regressione Word/Halley **a documento singolo**: questa tranche non autorizza ancora lo stress test di due modifiche attive.

Per la tranche di integrazione saranno necessari test reali su due o tre documenti di prova, almeno due enti autorizzati, chiusure fuori ordine, annullamenti e timeout del portale; mantenere protette le copie locali in caso di invio dubbio.


## Collaudo concluso — 0.5.2 Beta Build 19 (12 ottobre 2026)

L'autore ha confermato i cinque test di accessibilità sulla [PR #17](https://github.com/tiertoast/HalleyMac/pull/17) e il collaudo definitivo della Build 19 (compilazione, avvio, installazione dal DMG e flusso Word/Halley). La [Release v0.5.2-beta](https://github.com/tiertoast/HalleyMac/releases/tag/v0.5.2-beta) risulta pubblicata con checksum SHA-256. I controlli seguenti restano ripetibili nelle successive release; non rappresentano una certificazione di tutte le versioni macOS.

1. Dal codice sorgente di `v0.5.2-beta` (o dalla revisione definitiva del rilascio) eseguire `bash ./build.sh`, i test offline e `codesign --verify --deep --strict --verbose=2 dist/HalleyMac.app`.
2. Controllare `CFBundleShortVersionString=0.5.2`, `CFBundleVersion=19`, binario `arm64` e `LC_BUILD_VERSION minos 12.0`.
3. Avviare l'app definitiva e verificare nuovamente cometa, finestre, VoiceOver e navigazione da tastiera; verificare Word/Halley soltanto con un documento di prova autorizzato.
4. Generare `artifacts/HalleyMac-0.5.2-beta-build19-arm64.dmg`, confermare `shasum -a 256 -c artifacts/DMG_SHA256SUMS.txt` dalla directory corretta e installare **il DMG** sul Mac mini per il collaudo conclusivo.
5. Tag e pre-release `v0.5.2-beta` sono stati pubblicati dopo il collaudo. Mantenere invariato il tag `v0.5.1-beta.1` e non avviare GitHub Actions senza richiesta.




## Collaudo accessibilità 0.5.2 — registro dei controlli eseguiti

Questa sezione conserva il piano di prova della PR di sviluppo. L'autore ha dichiarato **5 test su 5 superati**; la 0.5.2 Beta Build 19 è oggi la versione pubblicata.

1. Compilare sul Mac Apple Silicon con `bash ./build.sh`; verificare compilazione, firma e `LC_BUILD_VERSION minos 12.0`. **Non produrre né pubblicare un nuovo DMG** prima del collaudo.
2. Attivare VoiceOver (`Comando-F5`, ove disponibile) e navigare nella finestra **Informazioni**: collegamenti GitHub e Licenza devono essere riconosciuti come pulsanti con scopo chiaro. La cometa decorativa non deve interrompere la lettura.
3. In **Impostazioni**, verificare le etichette dei popup Aspetto e Conservazione, checkbox notifiche, statistiche documenti e azioni Apri cartella / Pulisci / Elimina tutto. Nessuna azione distruttiva deve partire senza le conferme esistenti.
4. Con la navigazione da tastiera abilitata in macOS, usare `Tab` e `Shift-Tab`: attraversare i controlli nell'ordine previsto e attivarli con la tastiera, senza modificare accidentalmente le impostazioni.
5. Aprire il menu della cometa con VoiceOver e verificare che lo stato «Pronto / Apertura documento / Modifica / Invio / Attenzione richiesta» sia percepibile quando cambia, senza esporre nomi documenti o URL.
6. Confrontare i temi Automatico, Chiaro e Scuro, il contrasto dei testi secondari e l'ingrandimento/testo previsto da macOS; annotare eventuali troncamenti nelle finestre non ridimensionabili.
7. Ripetere un flusso Word/Halley autorizzato e il recupero manuale: questa PR **non modifica** il protocollo, il ciclo dei documenti o l'invio automatico. Nessuna verifica di richieste simultanee in questa milestone.

**Accessibilità base verificata manualmente dall'autore.** Per futuri collaudi conservare soltanto esiti e screenshot privi di dati amministrativi.


## Regressione correttiva 0.5.1 Beta · Build 18 (12 ottobre 2026)

La Build 17 distribuita incorporava **`LC_BUILD_VERSION minos 27.2`**, mentre il plist dichiarava macOS 12.0. Su Mac mini Apple Silicon con macOS 27.0.1 l'app non si avviava. **La Build 18 è stata collaudata e pubblicata il 12 ottobre 2026**; conserviamo i seguenti controlli come riferimento per le build future:

1. Compilare dalla revisione definitiva con `bash ./build.sh` su macOS 27.0.1 o toolchain autorizzata; confermare con `otool -l dist/HalleyMac.app/Contents/MacOS/HalleyMac | grep -A 6 LC_BUILD_VERSION` che `minos` sia **12.0** e con `file` che l'architettura sia `arm64`.
2. Verificare `CFBundleShortVersionString=0.5.1` e `CFBundleVersion=18`; eseguire `codesign --verify --deep --strict --verbose=2 dist/HalleyMac.app`.
3. Avviare l'app su Mac mini macOS 27.0.1, verificando menu cometa, Informazioni e Impostazioni.
4. Eseguire un test autorizzato di modifica/chiusura/invio Word/Halley, includendo documento non modificato e gestione degli esiti incerti, senza duplicare invii.
5. Generare `HalleyMac-0.5.1-beta-build18-arm64.dmg` e `DMG_SHA256SUMS.txt`; confermare `shasum -a 256 -c DMG_SHA256SUMS.txt` nella cartella `artifacts`, contenuti LICENSE/NOTICE e requisiti Mach-O dal bundle montato.
6. Testare **l'app installata dal DMG** su Mac mini prima di pubblicare tag `v0.5.1-beta.1` e nuova pre-release. Il valore `minos 12.0` da solo non dimostra compatibilità con ogni release macOS 12+.



### Verifica di manutenzione del codice

- Eseguire `bash -n build.sh install.sh scripts/build_dmg.sh` per controllare la sintassi degli script shell.
- Eseguire i test offline del protocollo e compilare la versione corrente (Build 19) con `bash ./build.sh`.
- Verificare che **Apri cartella documenti temporanei** apra la stessa directory mostrata nelle Impostazioni.
- Durante un invio, verificare la leggibilità di «Stato: Invio in corso» nei temi Chiaro e Scuro.
- Ripetere un invio automatico confermato e uno con notifiche disattivate; confermare che la gestione dei documenti e i messaggi restino invariati.
- Rigenerare il DMG e verificare la grafica già approvata e l'icona standard del volume.

## Controlli di rilascio 0.5.1 (storico pre-pubblicazione)

La Build 17 è stata collaudata localmente e il codice è già integrato in `main`. Controlli eseguiti prima del rilascio pubblico, conservati come riferimento per regressioni successive:

1. Compilare dalla versione aggiornata di `main` con `bash ./build.sh`. Controllare che `dist/HalleyMac.app/Contents/Resources/LICENSE` contenga il testo ufficiale **PolyForm Noncommercial 1.0.0** e che `NOTICE` contenga la riga `Required Notice: Copyright (c) 2026 Andrea Oregioni.`.
2. Rieseguire `bash ./scripts/build_dmg.sh artifacts`: deve verificare anche la presenza di LICENSE e NOTICE nel volume montato.
3. Verificare nel Finder il DMG, la firma ad-hoc, l'icona standard del volume e lo sfondo approvato; effettuare un rapido test di apertura app e notifiche.
4. Verificare che la descrizione della GitHub Release 0.5.1 includa il collegamento alla licenza e la riga di copyright obbligatoria.
5. **Prima della pubblicazione erano da verificare** cronologia Git, assenza di segreti/dati reali, titolarità delle risorse e impostazioni di sicurezza.

## Collaudo 0.5.1 Beta · Build 17 (registrazione delle prove eseguite)

**Collaudo eseguito localmente** sul ramo `feature/0.5.1-polish` prima del merge in `main`; GitHub Actions non sono state avviate.

1. Eseguire i test offline e `bash ./build.sh`. Verificare in `dist/HalleyMac.app/Contents/Info.plist` versione `0.5.1`, build `17`.
2. Aprire **Impostazioni**: «Notifiche di ricezione documenti» deve essere selezionata al primo avvio di un profilo esistente della 0.5.0 e dopo il primo avvio pulito; il valore deve persistere.
3. Eseguire un invio automatico con un documento fittizio autorizzato; **solo quando il server risponde HTTP 200 + OK** deve comparire la notifica: «Il server Halley ha confermato la ricezione del documento.» Nessun suono, nome del file, record, indirizzo o dato riservato. Al primo utilizzo macOS può richiedere il permesso.
4. Disattivare la preferenza e ripetere un invio confermato: nessuna notifica. Riattivarla e controllare il comportamento; se macOS ha negato il permesso, rispettare le impostazioni di sistema.
5. In caso di errore rete o risposta non confermata **non** mostrare una notifica di successo; l'RTF deve rimanere disponibile e la finestra di avviso deve mantenere il recupero manuale.
6. Eseguire un invio manuale di recupero e verificare che l'avviso precedente rimanga funzionante.
7. Generare il DMG con `bash ./scripts/build_dmg.sh artifacts`; aprirlo nel Finder e verificare che il volume montato abbia **l'icona standard di macOS**. L'icona di `HalleyMac.app`, sfondo spaziale, disposizione icone e trascinamento in Applicazioni devono essere invariati.
8. Se possibile, simulare un errore del monitoraggio Word per confermare che il registro diagnostico accetti un codice AppleScript numerico senza riportare URL, nomi di documenti o contenuti.

**Rimane da fare:** controllo VoiceOver/navigazione/contrasto approfondito nella 0.5.2.

**Italiano** · [English](TESTPLAN.en.md)

**Versione di riferimento: [0.5.2 Beta · Build 19](https://github.com/tiertoast/HalleyMac/releases/tag/v0.5.2-beta)**

Il flusso principale con Microsoft Word e Halley e l'installazione tramite DMG sono stati collaudati manualmente prima del rilascio. Questo piano raccoglie i controlli da ripetere dopo ogni modifica e distingue le prove di base dagli scenari ancora da approfondire. Non è una certificazione di compatibilità con tutti gli ambienti Halley o con tutte le versioni di Word.

**Usare esclusivamente documenti fittizi o di prova e account autorizzati.** Non allegare credenziali, RTF o catture di rete alle segnalazioni.

## 1. Installazione e interfaccia

- Scaricare il DMG dalla **Release**, non dagli artifact temporanei di GitHub Actions.
- Aprire il DMG: finestra Finder **600 × 400 pt**, sfondo spaziale Retina, titolo HalleyMac centrato, freccia arrotondata e collegamento Applications. Verificare la leggibilità delle etichette.
- Trascinare l'app in Applicazioni, aprirla e verificare la presenza della cometa nella **barra dei menu** (nessuna icona nel Dock, comportamento intenzionale).
- Verificare **Informazioni** (700 × 420 pt): cometa statica su fondo spaziale continuo, autore, versione **0.5.2**, build **19**, link GitHub e avvertenza di indipendenza dal fornitore.
- In **Impostazioni → Aspetto**, passare tra Automatico / Chiaro / Scuro, anche con le finestre aperte; cambiare il tema di macOS quando è selezionato Automatico. La scelta deve persistere dopo il riavvio dell'app.
- L'app è firmata ad-hoc, **non notarizzata**: un'eventuale autorizzazione iniziale deve avvenire nelle impostazioni Privacy e sicurezza, senza disattivare globalmente Gatekeeper.

## 2. Modifica e invio a Halley

1. Avviare HalleyMac e aprire un documento di prova nel gestionale tramite `halley://`.
2. Verificare che Microsoft Word apra direttamente **il documento corretto**.
3. Modificare, salvare sullo stesso RTF e chiudere quel documento; confermare l'invio e il contenuto restituito al gestionale.
4. Ripetere aprendo e chiudendo un documento **senza modifiche**: deve comunque essere effettuato l'invio previsto.
5. Se Word è già aperto con altri documenti, verificare che l'app non li chiuda e riconosca soltanto il file interessato.
6. Con un ambiente di prova autorizzato, ripetere sequenzialmente su due diversi sottodomini diretti `*.halleyas.com`, senza mescolare URL o file tra gli enti.
7. In caso di monitoraggio non riuscito, verificare la disponibilità dell'**invio manuale**.

**Esito incerto:** la risposta HTTP `OK` conferma la ricezione, non necessariamente tutte le elaborazioni applicative successive. Prima di ripetere un invio, controllare il documento nel gestionale.

## 3. Conservazione e pulizia

- In Impostazioni, scegliere **1 / 7 / 30 giorni / Mai**, riaprire la finestra e l'app, quindi verificare la persistenza. Il valore predefinito è **7 giorni**.
- Controllare i conteggi delle sessioni locali, confermate e protette.
- La pulizia ordinaria deve riguardare soltanto le copie con invio confermato e contenuto coerente con l'impronta SHA-256 registrata.
- **Non eliminare** sessioni pendenti, incerte, non classificate, provenienti da versioni precedenti o modificate dopo l'upload.
- Con Word aperto o una richiesta Halley attiva, le operazioni di pulizia devono essere bloccate secondo le salvaguardie implementate.
- **«Elimina tutto…»** è una procedura diversa dalla pulizia ordinaria: richiede doppia conferma e digitazione di `ELIMINA`; quando consentita, sposta l'intera cartella dei documenti nel Cestino e la ricrea. Verificare che l'annullamento lasci i dati intatti.

## 4. Scenari di robustezza da approfondire

- Connessione assente o interrotta durante download o invio.
- Word chiuso senza salvare le ultime modifiche.
- Word già aperto con documenti non correlati.
- Riavvio dell'app o arresto di Word durante una sessione pendente.
- Richieste ripetute, simultanee o sovrapposte: **non presumere il supporto a più operazioni attive**.
- Recupero dopo risposte server incerte, senza duplicare caricamenti.
- Accessibilità, VoiceOver e combinazioni di versioni macOS/Word.

Per ogni verifica annotare **versione macOS, versione Word, build/commit, browser, scenario ed esito**. Utilizzare soltanto eventi diagnostici anonimizzati.

## Test automatici locali

```bash
xcrun swiftc HalleyCore.swift HalleyProtectedOperation.swift HalleyDocumentStore.swift Tests/CoreTests.swift -o /tmp/halley-core-tests
/tmp/halley-core-tests
```

Per controllare il monitor di Word senza contattare Halley:

```bash
./test-word-monitor.sh
```

Build dell'app e installer DMG:

```bash
bash ./build.sh
bash ./scripts/build_dmg.sh artifacts
```

**GitHub Actions è a esecuzione manuale**, per evitare build macOS a ogni commit; i test e il packaging possono essere eseguiti localmente.
