# Cronologia delle versioni

## [0.8.2 — Build 36] — dicembre 2026 · in prova, non ancora pubblicata

- **Firma più rapida:** la ricerca del token e dei certificati parte insieme al download del documento invece di aspettarlo. Il componente di firma legge il documento solo quando HalleyMac lo ha salvato, con gli stessi controlli di prima. Se il download non riesce, si ferma e la cartella preparata viene tolta.
- **Record già inviato:** se Halley indica per una firma un numero di record già usato in un invio precedente, il caricamento resta bloccato come prima, ma la finestra lo dice chiaramente e chiede di ripetere la richiesta da Halley. Il registro riporta `signature.return.record_already_sent` invece del generico `signature.return.blocked`.

## [0.8.2 Beta — Build 35] — 17 dicembre 2026 · [Pubblicata](https://github.com/tiertoast/HalleyMac/releases/tag/v0.8.2-beta)

- **Avviso di nuova versione:** al massimo una volta al giorno HalleyMac controlla le release su GitHub e, se ce n'è una più recente, lo dice nel menu, che apre solo la pagina della release. Non invia dati di HalleyMac o di Halley (GitHub vede l'indirizzo IP, come per ogni sito) e non scarica né installa nulla; si disattiva in Impostazioni › Aggiornamenti.
- **Ricevuta di Halley:** quando Halley risponde esattamente «ok» all'invio delle firme, il menu «Firme CAdES recenti» mostra «Ricevuto da Halley» invece di «risposta ricevuta». Una risposta che dichiara un errore ora resta «Invio incerto» e la copia firmata non viene più cancellata dalla pulizia.
- **Una firma alla volta:** se ne è già aperta una, la nuova richiesta viene rifiutata prima di avvisare Halley, che così non resta in attesa.
- **Documenti scartati:** se un file da firmare non è un PDF o una busta `.p7m` valida, nella cartella «Istruzioni-firma» dei log resta solo la sua forma (dimensione e tipo di intestazione), mai il contenuto.
- **Nuovo bundle id** `io.github.tiertoast.halleymac` al posto del nome del prototipo: le impostazioni e l'ultimo certificato usato vengono ripresi automaticamente al primo avvio. Al primo uso macOS può chiedere di nuovo i permessi per Word e le notifiche.
- **Diagnostica delle istruzioni più chiusa:** nella cartella «Istruzioni-firma» nomi di chiave, funzioni ed estensioni compaiono solo se sono fra quelli noti di Halley; ogni altro nome diventa una misura, perché potrebbe contenere un cognome o un numero.
- Il registro degli eventi si chiama `halleymac.log` (prima `halley-0.5.0.log`, rinominato in automatico).
- Pulizia: tolte le opzioni di compilazione del prototipo, 19 script delle build 0.7–26 e le informazioni di compilazione (percorsi della macchina di build) dai binari; la verifica del pacchetto ora le rifiuta.

## [0.8.1 Beta — Build 34] — dicembre 2026 · prima release con la firma digitale

- **Halley non va più in timeout durante la firma:** il gestionale aspetta il plugin per circa 20 secondi e poi chiede «ripetere la richiesta?». Ora HalleyMac annuncia subito a Halley di aver preso in carico la firma, come già fa per Word, e la pagina attende finché il `.p7m` non arriva. Provato su Apple Silicon e Intel con firma singola dopo lunga attesa e firma di più file; cofirma da un secondo token su Apple Silicon.
- Il registro riporta l'esito dell'annuncio (`signature.start_post.ok` / `.failed`); la firma prosegue in ogni caso.
- **Firma di più file dal gestionale:** HalleyMac legge l'elenco dei documenti inviato da Halley e controlla ogni destinazione prima di firmare. Certificato e PIN si confermano una volta in una sola finestra; i documenti vengono firmati in sequenza (stop al primo errore) e tutti i `.p7m` tornano a Halley in un solo invio. Al massimo 10 documenti per volta.
- Istruzioni di firma rifiutate: la loro struttura, senza PIN, indirizzi, nomi o numeri, viene salvata in `~/Library/Logs/HalleyMac/Istruzioni-firma/` per la diagnosi.
- Cofirma di documenti `.p7m` già firmati e riuso del PIN inserito in Halley.
- Finestra di firma riordinata; se il token non è collegato, messaggio chiaro e «Riprova» senza riscaricare il documento; preselezione dell'ultimo certificato usato.
- Menu «Firme CAdES recenti» (documento, data, esito, Mostra nel Finder, Apri in Signum); copie in `Firme-CAdES` con pulizia secondo la durata delle Impostazioni.
- App universale Apple Silicon e Intel; test su XCTest per entrambe le architetture.
- Nuova icona Liquid Glass (Icon Composer) e finestra Informazioni aggiornata; voci del Portachiavi rinominate senza «prototipo».

## [0.8.0 — Build 26] — 30 ottobre 2026 · Daily Driver privato (non pubblicato)

- CAdES Signum 0.7 Beta 14 (`09316e0`) e OpenSC, firma attached RSA/SHA-256 con `signingTime`, verifica CMS e restituzione a Halley Cloud.
- Unica finestra nativa HalleyMac per certificato, PIN e consenso «Firma e carica», senza seconda icona generica nel Dock; una sola notifica dopo ricezione confermata.
- PIN via pipe anonima, worker PKCS#11 isolato, consenso singolo, prevenzione dei reinvii, nessun retry su esiti incerti.
- Test offline/GUI documentati e ciclo completo Cloud confermato dallo sviluppatore; portabilità OpenSC e guasti hardware/rete ancora da verificare.
- Sorgenti in `main`, arm64, firma ad-hoc e nessuna GitHub Release 0.8.0. [Compilazione e limiti](docs/BUILD_26.md).

## [0.6.1-beta] — 13 ottobre 2026 · Build 21 · [Pubblicata](https://github.com/tiertoast/HalleyMac/releases/tag/v0.6.1-beta)

- **Invii fail-closed:** HTTP 200 + `OK` dall'endpoint atteso e nessun errore rete necessari per la conferma; timeout, connessione persa, redirect o risposta inattesa non autorizzano reinvii.
- **Portachiavi:** stato `prepared` e corrispondenza di host/`nrec` obbligatori prima dell'upload; nessuna seconda POST per operazioni già `attempted`.
- **Menu più chiaro:** contatori separati fra documenti in modifica, da verificare, in apertura e in invio; informazioni e avvisi di errore semplificati.
- **Copie protette:** avvisi archiviabili e ripristinabili senza inviare o cancellare RTF, con data/ora della copia, impronta per rilevare modifiche e sezioni locali separate.
- **Impostazioni:** casella per nascondere le «Copie archiviate» senza cancellarle; menu aggiornato dopo «Elimina tutto…» e alla sua apertura; grafica Chiaro/Scuro e comandi allineati.
- **23:50:** notifica silenziosa solo con documenti Word effettivamente in modifica e ancora da inviare, senza POST forzate e con opzione disattivabile.
- **Collaudo riferito dall'autore:** suite offline, compilazione macOS, invio normale, disconnessione precedente alla chiusura Word, interfaccia e gestione copie. Restano da testare interruzione **durante** una POST e Portachiavi negato, oltre alla compatibilità estesa.
- **Pubblicazione completata:** [DMG 0.6.1 Build 21](https://github.com/tiertoast/HalleyMac/releases/download/v0.6.1-beta/HalleyMac-0.6.1-beta-build21-arm64.dmg), [checksum SHA-256](https://github.com/tiertoast/HalleyMac/releases/download/v0.6.1-beta/DMG_SHA256SUMS.txt) e [note IT/EN](docs/RELEASE_0.6.1.md). Tag annotato sul commit Build 21 di `main`; SHA-256 dell'asset DMG verificato nei metadati GitHub (`8bed2b00f15530a21a2c4d76e3d716ddb29943bf52ab58f9e50fb633ee3d5682`).


## [0.6.0-beta] — 13 ottobre 2026 · Build 20 · [Pubblicata](https://github.com/tiertoast/HalleyMac/releases/tag/v0.6.0-beta)

- **Tre documenti Halley contemporanei:** sessioni UUID indipendenti, menu per-documento, monitoraggio serializzato di Word e invii distinti; blocco della quarta richiesta.
- **Word e stabilità:** correzione dell'errore AppleScript `-1700` con tentativi controllati; documenti salvati senza scambi durante chiusure rapide o fuori ordine.
- **Recupero locale:** copie RTF protette dopo arresto forzato di Word e riavvio di HalleyMac; niente invio automatico di copie con esito incerto.
- **Ripresa manuale dell'operazione originale:** `host + nrec` salvati nel Portachiavi macOS per le nuove sessioni; voce «Invio manuale» disponibile solo prima di qualunque tentativo di POST. Registrazione `attempted` prima della rete per impedire duplicazioni.
- **Notifiche:** dopo un invio manuale recuperato e confermato dal server, soltanto notifica nativa silenziosa; avvisi di errore conservati.
- **Collaudo su Mac mini riferito come superato:** tre documenti in parallelo, ordine variabile, quarta richiesta, Word terminato, standby, riavvio app e recupero delle operazioni Halley. Rimangono da verificare guasti di rete/Portachiavi e due tenant simultanei.
- **Pubblicazione completata:** [DMG 0.6.0 Build 20](https://github.com/tiertoast/HalleyMac/releases/download/v0.6.0-beta/HalleyMac-0.6.0-beta-build20-arm64.dmg), [checksum SHA-256](https://github.com/tiertoast/HalleyMac/releases/download/v0.6.0-beta/DMG_SHA256SUMS.txt) e [note di rilascio IT/EN](docs/RELEASE_0.6.0.md). DMG installato, flusso Word/Halley e dialoghi finali verificati dall'autore; tag annotato sul commit Build 20.



## [0.5.2-beta] — 12 ottobre 2026 · Build 19 · [Pubblicata](https://github.com/tiertoast/HalleyMac/releases/tag/v0.5.2-beta)

- **Accessibilità (PR #17):** nomi e suggerimenti VoiceOver per i controlli di Informazioni e Impostazioni, ordine di navigazione Tab/Shift-Tab, stato accessibile della cometa nella barra dei menu e aumento del contrasto di alcuni testi secondari.
- **Collaudo della prima tranche:** compilazione, apertura app, controlli VoiceOver, tastiera, temi Chiaro/Scuro e regressione Word/Halley riferiti dall'autore come superati; codice già integrato in `main`.
- **Preparazione Build 19:** versione bundle 0.5.2, build 19, DMG distinto con verifica del deployment target arm64 macOS 12.0.
- **Pubblicazione completata:** [DMG Build 19](https://github.com/tiertoast/HalleyMac/releases/download/v0.5.2-beta/HalleyMac-0.5.2-beta-build19-arm64.dmg), checksum SHA-256 e [note di rilascio bilingui](docs/RELEASE_0.5.2.md) disponibili. Compilazione, installer e flusso Word/Halley collaudati dall'autore; asset e digest SHA-256 verificati sulla Release GitHub.


## [0.5.1-beta.1] — 12 ottobre 2026 · Build 18 · [Pubblicata](https://github.com/tiertoast/HalleyMac/releases/tag/v0.5.1-beta.1)

- Impostato esplicitamente il target Swift `arm64-apple-macosx12.0`; il controllo Mach-O impedisce la compilazione e il packaging con `minos` incompatibile con `Info.plist`.
- Corretta l'incompatibilità della Build 17, il cui binario richiedeva macOS 27.2: la build di prova corretta si avvia su Mac mini Apple Silicon con macOS 27.0.1.
- Numero di build incrementato a 18 e nome DMG distinto da quello storico; protocollo Halley, gestione documenti, interfaccia e licensing invariati.
- **Pubblicazione completata:** [DMG Build 18](https://github.com/tiertoast/HalleyMac/releases/download/v0.5.1-beta.1/HalleyMac-0.5.1-beta-build18-arm64.dmg), checksum SHA-256 e [note di rilascio bilingue](docs/RELEASE_0.5.1_BUILD18.md). Verificati installazione reale da DMG e flusso Word/Halley sul Mac mini.


## [0.5.1-beta] — 11 ottobre 2026 · Build 17 · [Release storica, sostituita dalla Build 18](https://github.com/tiertoast/HalleyMac/releases/tag/v0.5.1-beta)

- Notifica macOS silenziosa dopo conferma HTTP `200` + `OK` dell'invio. Attiva di default, disattivabile nelle Impostazioni; il permesso viene chiesto al primo invio riuscito o al riavvio della preferenza.
- Messaggio neutro, senza nomi file, URL, numeri o altre informazioni amministrative. In caso di invio incerto rimangono gli avvisi precedenti e il recupero manuale.
- Installer DMG: ripristinata l'icona standard del volume montato, lasciando invariati icona dell'app e sfondo Finder.
- Manutenzione: separazione del servizio notifiche e del registro diagnostico da `main.swift`; correzione della registrazione dei codici AppleScript numerici, mantenendo il filtro dei dati sensibili.
- Revisione conservativa dei sorgenti: rimossi commenti storici relativi alle build precedenti e chiarite le responsabilità dei componenti; riutilizzato il percorso documenti delle preferenze e uniformato il colore dello stato del menu nei temi chiaro/scuro.
- **Collaudata localmente**: test offline, compilazione, DMG, notifiche ON/OFF e flusso Word/Halley. Codice integrato in `main` e [pre-release 0.5.1 pubblicata](https://github.com/tiertoast/HalleyMac/releases/tag/v0.5.1-beta). Nessuna modifica al protocollo di invio.
- Preparazione alla pubblicazione del codice con [PolyForm Noncommercial 1.0.0](LICENSE), [NOTICE](NOTICE) e documentazione bilingue. LICENSE e NOTICE sono inclusi nell'app distribuita.
- Finestra «Informazioni»: copyright dell'autore, nome della licenza e pulsante che apre il testo ufficiale PolyForm.

**Italiano** · [English](CHANGELOG.en.md)

## [0.5.0-beta] — 10 ottobre 2026 · Build 16 · Pubblicata

- Identità grafica cometaria originale e simbolo monocromatico per la barra dei menu.
- Menu macOS con stato di modifica/invio, accesso ai documenti, diagnostica e avviso all'uscita.
- Finestra Informazioni compatta (700 × 420 pt) in due pannelli, con cometa originale statica, centrata e immersa in una nebulosa blu-viola.
- Distribuzione via DMG personalizzato 600 × 400 pt con sfondo spaziale Retina, freccia arrotondata, applicazione e collegamento Applicazioni, oltre allo ZIP.
- Aspetto Automatico / Chiaro / Scuro persistente: menu, Informazioni e Impostazioni coerenti con macOS.
- Impostazioni di conservazione 1/7/30 giorni o mai, pulizia manuale con conferma.
- Registro persistente delle sessioni e confronto SHA-256 con i file inviati.
- Protezione delle copie non confermate, modificate o appartenenti a versioni precedenti.
- Flusso Word / Halley e installazione DMG verificati manualmente prima della pubblicazione.
- Distribuzione da [GitHub Release](https://github.com/tiertoast/HalleyMac/releases/tag/v0.5.0-beta), build e packaging locale supportati; GitHub Actions attivabili solo manualmente.

## [0.4.6-beta] — 9 ottobre 2026

- Supporto ai sottodomini diretti `*.halleyas.com` senza elenco fisso di Comuni.
- Download, conferma e upload vincolati allo stesso ambiente e al percorso del documento.
- Compilazione AppleScript indipendente dalla presenza di Word sul runner GitHub.
- Verificato su due enti distinti, utilizzando lo stesso Mac e browser, uno alla volta: modifica, salvataggio, chiusura e registrazione sul gestionale riusciti.
- Client indipendente e non ufficiale, ancora Beta; operazioni contemporanee non verificate.

## [0.4.5-beta] — 9 ottobre 2026

Prima Beta funzionante verificata su un unico ambiente Halley autorizzato.

- Aggiunta la gestione nativa del protocollo `halley://` su macOS.
- Implementate la convalida e la lettura del file di istruzioni temporaneo e del documento RTF.
- Ricostruita la richiesta iniziale di conferma al server.
- Integrato Microsoft Word: rilevamento della chiusura del documento e invio automatico dell'RTF.
- Confermato l'invio automatico sia dopo modifiche salvate sia senza modifiche.
- Mantenuto l'invio manuale di recupero con diagnostica a eventi.
- Eliminata la finestra di conferma di debug: Word si apre direttamente.

**Verifica:** i flussi con e senza modifiche sono stati confermati in un ambiente autorizzato. Restano da approfondire la compatibilità tra versioni macOS/Word e i percorsi di recupero dagli errori.
