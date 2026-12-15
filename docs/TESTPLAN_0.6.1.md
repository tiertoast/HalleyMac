# Piano di verifica HalleyMac 0.6.1 — Affidabilità degli invii

**Stato:** **[0.6.1 Beta · Build 21 pubblicata](https://github.com/tiertoast/HalleyMac/releases/tag/v0.6.1-beta)** il 13 ottobre 2026. Integrate [PR #29](https://github.com/tiertoast/HalleyMac/pull/29) e [PR #30](https://github.com/tiertoast/HalleyMac/pull/30). Tag annotato sul commit di rilascio e **DMG + checksum presenti**; la 0.6.0 rimane disponibile come versione precedente.

## Checklist storica della pubblicazione 0.6.1 Beta · Build 21

1. Usare il commit di `main` integrato dopo la PR di release, senza ulteriori modifiche non collaudate al codice.
2. Sul Mac Apple Silicon, senza sessioni attive, eseguire `bash ./scripts/test_0.6.1.sh`, quindi `bash ./build.sh`. **Attese sei suite PASS**.
3. Verificare `CFBundleShortVersionString=0.6.1` e `CFBundleVersion=21`, target Mach-O **arm64 macOS 12.0**, licenza e NOTICE nell'app.
4. Eseguire `bash ./scripts/build_dmg.sh artifacts-061`, quindi `(cd artifacts-061 && shasum -a 256 -c DMG_SHA256SUMS.txt)`. Lo script rifiuta una cartella che contiene già un DMG o checksum, per preservare le versioni precedenti.
5. **Montare e installare dal DMG generato**, non limitarsi a testare l'app da `dist`. Controllare **Informazioni → 0.6.1 Beta · Build 21**, Impostazioni, toggle «Mostra copie archiviate», «Elimina tutto» che aggiorna il menu e avvio del protocollo `halley://`.
6. Utilizzare esclusivamente atti fittizi autorizzati per almeno un giro Word → Halley; verificare copia, notifiche e assenza di invii duplicati. Non ripetere test distruttivi su file reali.
7. Dopo conferma dell'autore e SHA-256 reale, creare **tag annotato `v0.6.1-beta`** sul commit versionato e la **GitHub pre-release** con DMG e `DMG_SHA256SUMS.txt`. Non avviare GitHub Actions per questa pubblicazione.
8. Soltanto dopo aver verificato gli asset online aggiornare i README IT/EN e la roadmap perché indichino 0.6.1 come versione pubblicata. Conservare `v0.6.0-beta`, `v0.5.2-beta` e i relativi artefatti, pulendo solo i branch già completamente integrati.

**Limiti Beta ancora aperti, documentati nella pre-release:** non abbiamo un test end-to-end di perdita rete a metà di una POST già in transito né di Portachiavi negato/bloccato. Restano inoltre scenari di operazione scaduta e due host distinti. Non segnare queste prove come superate.

## Obiettivi di sicurezza

- Solo **HTTP 200 + corpo OK**, dall'endpoint HTTPS del tenant previsto e **senza errori di rete**, autorizza `acknowledged`.
- Timeout, perdita rete, risposte senza ACK, HTTP non 200, redirect o host/percorso inatteso ⇒ **esito incerto**. Conservare RTF e bloccare qualunque retry automatico.
- Operazione protetta nel Portachiavi: lo stato `attempted` è **irreversibile** e impedisce una seconda POST; `host` e `nrec` devono corrispondere alla sessione attiva.
- Il menu non deve proporre «Invia documento salvato a Halley…» quando il Portachiavi indica che la POST è già stata tentata.
- Nessun URL, identificativo nrec, nome dell'atto o testo RTF nei log diagnostici; registrare soltanto categorie di errore.

## Verifiche offline (non collegano Halley)

Dalla cartella aggiornata di `main` su macOS:

```bash
bash ./scripts/test_0.6.1.sh
bash ./build.sh
```

La suite verifica:
- ACK valido, ACK assente/non valido/troppo grande;
- timeout e connessione persa, anche in presenza di un apparente OK;
- HTTP 201, 301, 401, 403, 408, 429, 500, 503;
- URL HTTP non sicuro, host diverso, percorso inatteso, porta o query;
- blocco del riutilizzo dell'operazione `attempted` e identità tenant/nrec diversa;
- regressioni su tre sessioni contemporanee, copie protette e recupero.

**Nota:** questi test sono deterministici e offline, ma non simulano il comportamento di un server Halley reale né il Portachiavi macOS in condizioni di errore. Non considerarli automaticamente come collaudo end-to-end.

**Esito riportato dall'autore (13/10/2026):** dopo la normalizzazione degli URL temporanei, tutte e quattro le suite offline hanno restituito `OK`. Questo non dimostra ancora il comportamento di una POST realmente interrotta o di un Portachiavi negato.

## Chiarimenti sul comportamento osservato di Halley web

**Prove multi-browser già effettuate dall'autore:** 2–3 documenti simultanei su più schede dello stesso browser **e** su browser diversi, con autenticazione distinta per ogni pagina, risultano funzionanti nella 0.6.0. Queste prove verificano richieste indipendenti dello **stesso ambiente/ente**, non la separazione fra tenant differenti.

**Due tenant distinti** significa due gestionali Halley con **host differenti**, ad esempio `ente-a.halleyas.com` e `ente-b.halleyas.com` (nomi solo illustrativi), ciascuno con proprio `nrec`: anche usando due browser/login sul medesimo host si tratta comunque dello stesso tenant. **Se non si dispone di un secondo ente autorizzato, non effettuare questo collaudo end-to-end**: l'isolamento è già coperto dai test offline e la prova reale rimane non eseguita.

**Attesa del browser:** secondo l'osservazione dell'autore, ogni scheda Halley resta in attesa finché il plugin non restituisce la risposta; non riceve automaticamente lo stato di Word. La sessione del browser/gestionale è distinta dalla sessione locale conservata in HalleyMac.

**Reset quotidiano segnalato alle ore 00:00:** l'autore osserva che Halley web azzera le sessioni aperte e richiede un nuovo login. Non assumere che un `nrec` salvato prima della mezzanotte resti valido o che un HTTP `200 + OK` dopo il reset sblocchi la vecchia scheda. Per questa prima tranche evitare test distruttivi attraversando la mezzanotte. Verificare prima lo stato sul portale dopo il nuovo accesso; per un RTF ancora da consegnare, avviare eventualmente una nuova richiesta e riportare il testo salvato **senza ripetere una POST incerta**. La validità server effettiva dopo il reset resta da collaudare.

**Nota sui test locali:** il primo run su Mac mini ha superato UploadOutcome, ProtectedOperation e ConcurrentSession, ma `CoreTests.swift:175` è fallito per un confronto di URL non normalizzati. Il confronto precedente dello stesso insieme di file, effettuato con `standardizedFileURL`, era passato. Il test è stato corretto per normalizzare tutti gli URL recuperati; rieseguire la suite e segnalare eventuali ulteriori asserzioni.

## Avviso facoltativo delle 23:50 — **solo Word in attesa di invio**

**Richiesta approvata dall'autore:** notifica silenziosa alle **23:50** (o nel resto della fascia 23:50–23:59 quando una sessione nasce più tardi), **solo se esiste almeno un documento Word effettivamente avviato tramite HalleyMac, ancora in modifica e mai inviato**.

- L'app verifica `registry.phase == .editing`, RTF locale presente, monitor Word attivo per quello specifico UUID e record Portachiavi `prepared` valido per host/`nrec` correnti.
- **Nessun avviso** quando HalleyMac è inattivo; quando esistono soltanto sessioni `preparing`, `uploading`, `uncertain` o `needsAttention`; quando ci sono solo vecchie copie recuperabili; quando la POST risulta già `attempted`; quando Word non è stato ancora aperto; o dopo mezzanotte.
- **Al massimo una notifica al giorno** con data locale persistita in `UserDefaults` anche dopo il riavvio. Nessun nome atto, host, URL, nrec o contenuto nei banner e nei dati di preferenza.
- Checkbox indipendente in **Impostazioni**, inizialmente attiva: «Avviso alle 23:50 per documenti Word da inviare». Rispettare l'autorizzazione notifiche di macOS. Non usare l'opzione delle notifiche di ricezione per silenziare gli avvisi di scadenza: sono preferenze indipendenti.
- **Nessuna POST alle 23:59, chiusura forzata di Word o cambio di stato per l'avviso**. Alla chiusura volontaria di Word l'invio continua secondo i controlli ordinari.
- Il reset giornaliero delle sessioni web alle 00:00 è un comportamento osservato dall'autore, non un meccanismo di handshake documentato. Non assumere che il vecchio `nrec` funzioni dopo tale orario.

### Test deterministici

`Tests/MidnightReminderTests.swift` verifica 23:49 (no), 23:50/23:59 (sì), 00:00 (no), nessuna sessione (no), opzione disattivata (no), seconda notifica nello stesso giorno (no), giorno successivo (sì), e fasi Word `preparing/editing/uploading/uncertain/needsAttention` con/senza monitor.

Integrazione UI da verificare visivamente sul Mac mini: impaginazione delle Impostazioni (tema Chiaro/Scuro), checkbox e navigazione VoiceOver/Tab, permesso notifiche negato, banner silenzioso e nessun avviso con zero documenti. **Non modificare l'orologio di sistema della postazione di lavoro** per il test: la verifica di fasce orarie avviene offline tramite date simulate.

## Rifinitura Impostazioni e comandi — verifica finale Mac mini

La revisione 0.6.1 organizza la finestra in tre sezioni **Aspetto**, **Notifiche**, **Documenti temporanei**, mantenendo invariati i controlli effettivi e la logica distruttiva delle pulizie.

- **Notifiche:** ora la breve nota di ricezione deve essere interamente visibile; l'opzione delle 23:50 spiega che l'autore ha osservato il reset delle sessioni Halley web a mezzanotte. Riguarda solo documenti Word ancora da inviare, non causa trasferimenti programmati.
- **Documenti:** testo descrittivo su più righe (senza troncamento) e pulsante **«Pulisci copie inviate…»** interamente leggibile. I pulsanti `Apri cartella` (135 pt) e `Pulisci copie inviate…` (195 pt) sono affiancati con 10 pt di spazio; sotto, `Elimina tutto…` occupa la **stessa larghezza complessiva (340 pt)**, con testo **rosso semibold**. Le **due conferme di sicurezza** sono immutate.
- **Liquid Glass:** il precedente sfondo `NSGlassEffectView` attorno ai pulsanti è stato **rimosso su richiesta dell'autore**, perché disturbava visivamente nei temi Chiaro e Scuro. I comandi ora usano solo **AppKit nativo** a tutte le versioni macOS supportate. Ogni possibile impiego futuro di Liquid Glass verrà valutato **separatamente**, non in questa fascia di comandi.
- **Da controllare visivamente:** sezioni distinte, nessuna nota troncata, stessa larghezza dei due pulsanti sopra e di «Elimina tutto…», allineamento del margine sinistro, testo rosso semibold leggibile in Chiaro/Scuro, Tab/Shift-Tab/VoiceOver e contrasto aumentato. Verificare che **non compaia più il contenitore di vetro**.
- **Regressione:** i pulsanti Apri cartella, Pulisci copie inviate (solo ACK) ed Elimina tutto (doppia conferma) devono conservare azioni e salvaguardie esistenti. L'avviso delle 23:50 si controlla con date simulate, **senza** cambiare l'ora del Mac.

### Correzione apertura Impostazioni (dopo allineamento dei pulsanti)

La prima revisione che allineava `Elimina tutto…` ai due pulsanti superiori ha attivato un vincolo Auto Layout **prima** di inserire entrambi i controlli nella stessa gerarchia. AppKit può sollevare un'eccezione alla pressione di `Impostazioni…`, dando l'impressione che il comando non risponda.

**Correzione su PR #29:** prima `stack.addArrangedSubview(removeAll)`, poi `NSLayoutConstraint.activate` per larghezza e allineamento sinistro rispetto a `actions`. Il pulsante resta 340 pt, testo rosso semibold, nessun vetro o modifica alle azioni di cancellazione.

**Regressione da confermare sul Mac mini:**
- [x] Apertura di `Impostazioni…` dalla barra dei menu ripristinata: l'autore ha condiviso gli screenshot della finestra aperta dopo il fix Auto Layout (13/10/2026).
- [ ] Riapertura dopo aver chiuso la finestra; opzioni e statistiche correttamente conservate.
- [x] I tre pulsanti sono **visibili e correttamente allineati**, con «Elimina tutto…» esteso alla larghezza complessiva, verificato dagli screenshot Chiaro/Scuro dell'autore.
- [x] **Pulsanti funzionanti**, secondo la conferma dell'autore (13/10/2026), oltre all'approvazione grafica Chiaro/Scuro. Il test delle due conferme distruttive con annullamento e senza eliminare copie resta da documentare separatamente.
- [x] Impaginazione, assenza di vetro e rosso semibold verificati negli screenshot **Chiaro/Scuro** dell'autore.
- [ ] Navigazione Tab/VoiceOver e doppia conferma distruttiva senza eliminare file ancora da verificare.
- [ ] `bash ./scripts/test_0.6.1.sh` e `bash ./build.sh` superati dopo `git pull`.

## Test 1 e Test 2 sul nuovo Mac — esiti osservati (13/10/2026)

L'autore ha confermato **Test 1 positivo**: il normale invio Word → Halley funziona nella build sperimentale 0.6.1.

Per il **Test 2**, l'autore ha disconnesso il Mac dopo aver aperto un documento di prova in Word e prima di chiuderlo. L'app ha mostrato correttamente il messaggio di invio non confermato per connessione interrotta/scaduta; dopo la riconnessione è rimasto lo stato «Invio da verificare», con «Mostra copia locale» e **senza comando per ritentare la POST**. L'autore ha inoltre osservato che la scheda Halley web si è liberata. **Questa prova non dimostra un'interruzione avvenuta a metà di una POST realmente già in transito**, né che tutti i server Halley liberino la scheda in caso di perdita rete.

### Rifiniture UX richieste in conseguenza dei test — implementate, da collaudare

- **Errore invio:** titolo «Invio non confermato» e tre paragrafi separati (mancata conferma, motivo, copia protetta e verifica sul portale), pulsanti «Ho capito» / «Mostra copia locale».
- **Elenco sessioni:** comando rinominato **«Rimuovi avviso…»**. La conferma **«Ho capito, rimuovi avviso»** spiega che rimuove soltanto la segnalazione dal registro attivo, **non** modifica la scheda web, **non** invia né cancella documenti e **non** registra un ACK. La rimozione non deve essere confusa con una verifica del server; prima di una nuova modifica occorre controllare Halley. La copia locale resta protetta e compare nell'elenco copie recuperabili.
- **Riepilogo in alto al menu:** fase modifica separata da fase da verificare, in **righe grigie distinte**; anche invio e apertura hanno contatori propri. «Documenti in lavorazione (N/3)» indica quanti **slot locali** sono occupati, comprese le segnalazioni da verificare finché non vengono rimosse.
- **Nuova suite offline `SessionStatusTests.swift`:** deve verificare 1 modifica + 1 invio incerto, altre fasi, rilascio dell'avviso e capacità ancora occupata. È stata aggiunta a `scripts/test_0.6.1.sh` (ora **sei** suite).

**Retest Mac necessario:** `bash ./scripts/test_0.6.1.sh && bash ./build.sh`; riprodurre un documento in modifica più uno da verificare, controllare due righe grigie, verificare «Mostra copia locale», annullare una volta «Rimuovi avviso…» e poi confermare «Ho capito, rimuovi avviso», senza cancellare file, senza segnare un ACK e senza inviare una seconda POST. Il test di Portachiavi negato e la simulazione di perdita rete a metà POST restano aperti.

## Copie locali da verificare — origine e archiviazione reversibile (QA pendente)

**Osservazione dell'autore (13/10/2026):** con una sessione «Invio da verificare» e una «In modifica», compariva anche «Copie da verificare dopo riavvio (1)» senza riavvio apparente. La causa architetturale è la scansione delle copie **prive di ricevuta HTTP OK** nel percorso locale: vengono mostrate le copie precedenti non appartenenti agli UUID attualmente attivi. Un RTF può derivare da un invio incerto, una sessione rimossa dal registro, un'interruzione dell'app o una versione precedente. **Il solo contatore non identifica con certezza quale prova l'abbia generato.**

**Miglioramenti in PR #29, da collaudare sul Mac:**
- Sottomenu rinominato **«Copie locali da verificare (N)»**, senza affermare che siano prodotte esclusivamente dopo un riavvio. Ogni copia mostra fase e **data/ora di creazione** locale per riconoscere la prova.
- «**Perché queste copie sono qui?…**» apre una guida breve: lo stato locale NON costituisce ricevuta, nessuna POST automatica, come recuperare il documento.
- Per ciascuna copia: **«Archivia avviso…»**, previa conferma, rimuove la segnalazione attiva senza eliminare l'RTF o creare un falso ACK. Sposta la copia in **«Copie archiviate (N)»**, da cui «Mostra copia locale» e «Ripristina avviso» sono sempre disponibili.
- L'azione «**Rimuovi avviso…**» di una sessione incerta archivia l'RTF **prima** di liberare lo slot del registro; il medesimo avviso non deve ricomparire immediatamente come copia da verificare.
- Lo stato di archiviazione usa soltanto un file locale nascosto `.halleymac-reviewed.json` contenente UUID, data e digest della copia RTF, mai URL/host/nrec, e **non** modifica il manifest `.halleymac-session.json` o il Portachiavi. La pulizia degli ACK **non** deve cancellare copie archiviate, perché rimangono pendenti/incerte/legacy.
- Se il file RTF cambia dopo l'archiviazione o il marker non è valido, la copia deve **tornare da verificare**; non va occultato contenuto nuovo. Un archivio può essere ripristinato senza registrare la ricezione Halley e senza inviare dati.

**Test già aggiunti a `CoreTests.swift` (non ancora rieseguiti sul Mac):** archiviazione di copia incerta e legacy, persistenza al riavvio, recupero e ripristino, conservazione dei contenuti e delle statistiche `acknowledged`, marker alterato o contenuto modificato e rifiuto di RTF simbolici.

**Prova manuale consigliata con documenti fittizi:** seleziona la copia da verificare, osserva data/ora e stato, usa «Mostra copia locale», poi «Archivia avviso…». Verifica che compaia in «Copie archiviate», che l'RTF esista ancora e che non parta alcuna POST. Scegli «Ripristina avviso» e verifica il ritorno. Infine usa «Rimuovi avviso…» su una sessione incerta esistente; deve sparire dal riepilogo e comparire fra le copie archiviate, non fra quelle da verificare. **Non eliminare il documento dal Finder per testare questa funzione.**

## Elimina tutto e visibilità delle copie archiviate — correzione della UI (QA Mac da eseguire)

**Difetto riferito dall'autore:** dopo aver usato «Elimina tutto…» nelle Impostazioni, alcune vecchie voci in «Copie archiviate» restavano nel menu finché non venivano cliccate. Non erano copie ancora presenti, ma **voci del menu non ricalcolate** dopo la rimozione asincrona nel Cestino.

**Correzioni nel branch 0.6.1:**
- Il delegate delle Impostazioni richiama `refreshSessionMenu()` (che ricostruisce anche entrambi gli elenchi delle copie) **dopo il completamento di `NSWorkspace.recycle`** e dopo la pulizia manuale dei soli ACK; questo vale anche nel caso di errore o ricreazione fallita della cartella.
- Il menu principale esegue una nuova scansione alla sua apertura tramite `NSMenuDelegate.menuNeedsUpdate`: anche cancellazioni fatte esternamente nel Finder non devono lasciare voci obsolete.
- Nuova casella, inizialmente attiva, nelle Impostazioni: **«Mostra copie archiviate nel menu»**. La scelta è persistente e aggiorna immediatamente il menu. Disattivarla **non** elimina nulla: copia RTF, manifest e marker di archivio restano sul disco; riattivandola si può ancora mostrare o ripristinare ogni copia.
- La suite `CoreTests` ora simula la rimozione della cartella radice in una **directory temporanea isolata**: dopo la ricreazione risultano **zero** sessioni, copie da verificare e copie archiviate. Non modifica i documenti dell'utente.

### Verifica manuale consigliata sul Mac

1. `git pull --ff-only origin feature/0.6.1-upload-outcomes`, `bash ./scripts/test_0.6.1.sh` e `bash ./build.sh` oppure `bash ./install.sh` dopo aver chiuso le sessioni Word.
2. Con una copia **di prova** già archiviata, aprire Impostazioni e togliere «Mostra copie archiviate nel menu». Il gruppo deve sparire **subito**. Riattivare: lo stesso gruppo e file devono riapparire. Chiudere/riaprire l'app: il valore della casella deve persistere.
3. Per provare «Elimina tutto…» usare **solo documenti fittizi non importanti**: chiudere Word, completare la doppia conferma e attendere l'operazione Cestino. Dopo la finestra di conferma, aprire il menu: **non devono comparire copie archiviate né da verificare**, senza cliccare prima voci obsolete.
4. Con Word chiuso, cancellazioni esterne nel Finder devono essere rilevate **alla successiva apertura del menu**, non solo dopo la selezione dell'elemento.
5. Verificare in tema Chiaro/Scuro e con Tab che la nuova casella sia leggibile e i tre pulsanti già approvati restino allineati. **Non** eliminare RTF reali per collaudare la funzione.

## Collaudi su Mac — solo documenti fittizi e ambiente autorizzato

1. **Regressione funzionale:** un documento, poi tre contemporanei con chiusura fuori ordine; nessuna regressione dell'invio confermato, notifica silenziosa solo dopo HTTP 200 + OK.
2. **Rete interrotta durante una POST di prova:** interrompere la connessione solamente su un'operazione **fittizia e sacrificabile**. Non presupporre che la richiesta non abbia raggiunto Halley. Controllare che app e Portachiavi lascino l'esito come incerto, conservino RTF, **non consentano un secondo POST** e invitino a verificare il portale.
3. **Ripresa dopo riavvio con esito incerto:** dopo l'interruzione, riavviare HalleyMac. La copia deve essere disponibile nel menu di recupero, ma **senza «Invio manuale»** per lo stesso nrec già tentato.
4. **Portachiavi non disponibile:** in un ambiente di test separato e senza modificare il Portachiavi di lavoro, simulare accesso negato/bloccato. L'app deve conservare l'RTF e non inviare quando non può verificare lo stato protetto.
5. **Due tenant distinti (solo se disponibili e autorizzati):** il collaudo multi-browser sullo stesso ente è già stato superato nella 0.6.0. Un secondo tenant richiede un **host Halley differente**. Non confondere i documenti o l'identificativo `nrec`; un host diverso non deve autorizzare il POST. Non pubblicare URL o numeri reali.
6. **Reset sessioni alle 00:00 (da verificare con cautela):** non assumere che le vecchie operazioni rimangano valide dopo il nuovo login; nessuna ritrasmissione di una POST incerta. Usare solo copie fittizie e verificare il comportamento del portale prima di qualsiasi invio.

Per ogni prova annotare solo build, pass/fail, tipo di errore e presenza della copia locale. **Non** pubblicare screenshot contenenti atti amministrativi, URL del tenant o ID.

## Condizioni per la 0.6.1 Beta

- [x] Policy offline di risposta HTTP + ACK condivisa tra invii automatici e recuperati.
- [x] Suite offline per risposte HTTP, timeout, host e percorso non autorizzati.
- [x] Verifica pre-invio del Portachiavi per sessione e tenant; menu manuale disabilitato quando `attempted`.
- [x] **Prime cinque suite offline superate sul Mac mini (13/10/2026):** UploadOutcome, ProtectedOperation, ConcurrentSession, MidnightReminder e CoreTests, con `bash ./build.sh` confermato. La sesta suite `SessionStatusTests` è stata aggiunta successivamente; il risultato finale di questa suite non è riportato integralmente nella conversazione, pur avendo l'autore confermato il collaudo della build.
- [x] **Avviso 23:50 — test offline Mac mini superato (13/10/2026):** quinto gruppo `MidnightReminderTests` passato, inclusi fascia 23:50–23:59, nessuna sessione, deduplicazione giornaliera e sessioni già in POST.
- [x] **Impostazioni — collaudo grafico Mac mini completato:** screenshot Chiaro/Scuro confermati dall'autore, tre pulsanti allineati e «Elimina tutto…» rosso semibold, senza effetto vetro aggiuntivo. La finestra si apre dopo il fix Auto Layout.
- [ ] **Controlli ancora aperti:** Tab/VoiceOver, doppia conferma distruttiva annullata senza eliminazioni, permessi macOS, banner reale delle 23:50 con Word aperto e Portachiavi negato. I pulsanti sono stati confermati funzionanti dall'autore.
- [x] **Nuova presentazione degli stati separati:** l'autore ha verificato sul Mac la corretta visualizzazione di 1 documento in modifica e 1 da verificare, più il rispettivo sottomenu.
- [x] **Archivio copie e gestione avvisi:** l'autore ha verificato archiviazione reversibile delle copie e utilizzo del menu. Il controllo della copia locale e il vincolo anti-doppio invio restano coperti dai test e dalla prova con rete assente.
- [x] **Eliminazione e menu archivio:** l'autore ha collaudato la scomparsa delle voci obsolete dopo «Elimina tutto…» e l'opzione per nascondere/mostrare le copie archiviate senza eliminarle.
- [x] **Disconnessione prima della chiusura Word su documento fittizio:** esito incerto, RTF protetto, nessun comando di re-POST, scheda Halley liberata secondo l'osservazione dell'autore.
- [ ] **Perdita di rete esattamente durante la POST in transito**, distinta dalla prova precedente, ancora da simulare in ambiente controllato.
- [ ] **Prova Portachiavi negato/bloccato** e crash/riavvio post-`attempted`.
- [ ] Conferma della regressione funzionale su documenti 1/3 e della separazione di due tenant.
- [x] **Pubblicazione verificata da GitHub:** tag annotato `v0.6.1-beta`, commit previsto, DMG Build 21 e asset checksum disponibili. Digest SHA-256 del DMG fornito da GitHub: `8bed2b00f15530a21a2c4d76e3d716ddb29943bf52ab58f9e50fb633ee3d5682`.
- [ ] **Resta utile conservare l'output locale** della verifica `shasum -a 256 -c DMG_SHA256SUMS.txt` e del primo avvio dall'installer, se disponibile; il semplice caricamento degli asset su GitHub non lo documenta.

La 0.6.0 pubblicata **non è stata modificata**. La 0.6.1 Beta Build 21 è ora pubblicata; non sono stati avviati workflow GitHub Actions specificamente per questa pubblicazione. Restano aperti i test di guasto indicati sopra.
