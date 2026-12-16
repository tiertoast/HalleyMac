# Roadmap di HalleyMac

**Italiano** · [English](ROADMAP.en.md)

## Stato attuale — 0.8.1 Build 33 (privata)

- [x] Signum/OpenSC CAdES, verifica CMS e restituzione a Halley Cloud (0.8.0 Build 26).
- [x] Cofirma di `.p7m` già firmati e riuso del PIN inserito in Halley (0.8.1).
- [x] Finestra di firma riordinata: «Riprova» se il token non è collegato, ultimo certificato preselezionato.
- [x] Menu «Firme CAdES recenti» e copie in `Firme-CAdES` con pulizia secondo le Impostazioni.
- [x] **Firma di più file dal gestionale** (Build 33): una finestra e una conferma, firme in sequenza, un solo invio a Halley. Provata dallo sviluppatore su due PDF del protocollo il 16 dicembre 2026.
- [x] App universale Apple Silicon e Intel; test XCTest su entrambe le architetture.
- [ ] **Prova Intel con il token** prima di integrare in `main` ([PR #35](https://github.com/tiertoast/HalleyMac/pull/35)); su Intel avvio, download e messaggio «nessun token» sono già verificati.
- [ ] Firma multipla con allegati `.p7m` del protocollo: oggi Halley va in errore lato server prima di chiamare il plugin; da riprovare in altre procedure (determine, ecc.).
- [ ] Compatibilità su altri Mac/OpenSC e carte CNS separate.

[Build 26](BUILD_26.md) · [Contratto Signum/OpenSC](SIGNUM_MIGRATION_0.8.md). Le milestone 0.6.x sotto sono storiche.

### Affidabilità ancora da provare (dalla ex issue #4)
- [ ] Perdita di rete durante una POST già partita (RTF e CAdES): copia e stato `attempted` conservati, nessuna ripetizione.
- [ ] Portachiavi negato, bloccato o non disponibile: nessuna POST non protetta, documento sempre recuperabile.
- [ ] Chiusura forzata di HalleyMac nelle fasi critiche (prima e dopo `attempted`): nessun doppio invio.
- [ ] Due enti Halley distinti in contemporanea, se si ha accesso autorizzato a un secondo ente.
- [ ] Sessione Halley scaduta o reset di mezzanotte: procedura di ripristino senza POST ripetute.
- [ ] Guasti del token durante la firma (estrazione, PIN bloccato).

**Deciso:** niente notifiche di sistema per gli errori (ex issue #2). Errori ed esiti incerti restano negli avvisi espliciti dell'app, per non far sembrare concluso un invio incerto.

La **[0.6.1 Beta · Build 21](https://github.com/tiertoast/HalleyMac/releases/tag/v0.6.1-beta)** è la versione pubblicata più recente. Rafforza la conferma degli invii, distingue gli stati dei documenti e rende reversibile l'archiviazione degli avvisi. La [0.6.0 Beta · Build 20](https://github.com/tiertoast/HalleyMac/releases/tag/v0.6.0-beta) resta disponibile come versione precedente. Le prove di perdita rete a metà POST, Portachiavi negato e due enti distinti restano aperte.

## 0.5.0 — Identità grafica, interfaccia e gestione documenti ✅
Rilasciata il **10 ottobre 2026**. Include interfaccia nativa, DMG personalizzato e pulizia sicura delle copie locali. Conserva le richieste non confermate, verifica l'impronta SHA-256 dei documenti inviati e blocca le operazioni distruttive durante le attività non sicure. Build e installer sono stati verificati localmente.

- [x] Icona originale dell'app e icona monocromatica per la barra dei menu.
- [x] Menu con stati Pronto / Modifica / Invio / Intervento necessario, collaudato nel flusso Word/Halley.
- [x] Finestra Informazioni compatta (700 × 420 pt) a due pannelli: crediti a sinistra, cometa statica di medie dimensioni al centro dello spazio a destra.
- [x] Installer .dmg da 600 × 400 pt con sfondo spaziale Retina, freccia arrotondata e collegamento Applicazioni.
- [x] Preferenza Aspetto: Automatico / Chiaro / Scuro (default Automatico), aggiorna menu e finestre senza riavvio.
- [x] Primo collaudo di accessibilità e VoiceOver completato nella 0.5.2; ulteriori verifiche di compatibilità sono previste per la 0.6.0.

### Secondo step — Impostazioni
- [x] Pannello Impostazioni con scelta durata: 1 / 7 / 30 giorni / Mai.
- [x] Apri cartella documenti e preferenze persistenti.
- [x] Pulsante di pulizia con anteprima e conferma.

### Terzo step — Documenti temporanei
- [x] Registro persistente dello stato delle sessioni (pendente / riuscito / incerto).
- [x] Pulizia soltanto delle sessioni con invio confermato, escluse quelle aperte o non classificate.
- [x] Test di recupero dopo riavvio, cancellazioni parziali e file creati da versioni precedenti.
- [x] Nessuna cancellazione automatica dei documenti precedenti alla gestione degli stati.

## [0.5.1 — Notifiche e manutenzione](https://github.com/tiertoast/HalleyMac/issues/12) (Build 17, pubblicata l'11 ottobre 2026)
- [x] Notifica nativa di ricezione confermata: attiva di default, senza suoni, testo generico e autorizzazione gestita da macOS.
- [x] Preferenza per disattivare/riattivare le notifiche.
- [x] Volume DMG con icona standard macOS; icona dell'app e scena Finder conservate.
- [x] Separazione dei componenti per notifiche e registro diagnostico; filtro degli eventi e codice d'errore AppleScript verificabile.
- [x] Compilazione locale, test offline, notifiche ON/OFF, DMG e regressione Word/Halley superati; merge su `main` effettuato.
- [x] Conservati gli avvisi di errore e l'invio manuale; nessuna notifica di successo in caso di esito incerto.
- [x] Merge della [PR #10](https://github.com/tiertoast/HalleyMac/pull/10): PolyForm Noncommercial 1.0.0, copyright, finestra Informazioni con link alla licenza, file LICENSE/NOTICE nel bundle e documentazione bilingue.
- [x] Test locale della build e DMG con licenza e «Informazioni» superato; scansione cronologia Git con Gitleaks senza segnalazioni.
- [x] Repository pubblico, ruleset `Protect main` attivo, tag annotato `v0.5.1-beta` e [pre-release con DMG e checksum](https://github.com/tiertoast/HalleyMac/releases/tag/v0.5.1-beta). [Issue #12](https://github.com/tiertoast/HalleyMac/issues/12) completata.

### Build 18 — Correzione compatibilità macOS ✅ (12 ottobre 2026)
- [x] Target Swift esplicito `arm64-apple-macosx12.0` e verifica del requisito Mach-O prima di firmare e creare il DMG.
- [x] Versione 0.5.1, numero build 18, tag `v0.5.1-beta.1`, DMG con nome distinto e checksum SHA-256.
- [x] Installazione reale dal DMG e flusso Word/Halley verificati su Mac mini Apple Silicon con macOS 27.0.1.
- [x] [Release Build 18](https://github.com/tiertoast/HalleyMac/releases/tag/v0.5.1-beta.1) pubblicata; [note di rilascio](RELEASE_0.5.1_BUILD18.md) disponibili in italiano e inglese. Il funzionamento su tutte le versioni macOS 12+ resta da verificare.

## [0.5.2 — Accessibilità](https://github.com/tiertoast/HalleyMac/issues/11) — Build 19 pubblicata il 12 ottobre 2026 ✅
- [x] [PR #17](https://github.com/tiertoast/HalleyMac/pull/17) integrata in `main`: nomi/suggerimenti VoiceOver, stato della barra dei menu, ordine focus nelle finestre Informazioni e Impostazioni.
- [x] L'autore ha confermato i cinque test manuali: interfaccia, Tab/Shift-Tab, VoiceOver, contrasto/temi e flusso Word/Halley.
- [x] [PR #18](https://github.com/tiertoast/HalleyMac/pull/18) integrata: **0.5.2 Beta Build 19**, requisito binario macOS 12.0 verificato e packaging DMG dedicato.
- [x] Installazione dal DMG Build 19, compilazione e flusso Word/Halley collaudati dall'autore; checksum locale riferito come verificato.
- [x] [Release v0.5.2-beta](https://github.com/tiertoast/HalleyMac/releases/tag/v0.5.2-beta) pubblicata con installer, digest SHA-256 e [note bilingui](RELEASE_0.5.2.md). Compatibilità pratica con tutte le versioni macOS 12+ ancora da documentare.

## [0.6.0 Beta — Build 20](https://github.com/tiertoast/HalleyMac/releases/tag/v0.6.0-beta) ✅ Pubblicata il 13 ottobre 2026

La 0.6.0 introduce **fino a tre documenti Halley in lavorazione simultanea**, ciascuno con sessione UUID, RTF locale, monitor Microsoft Word e POST indipendenti. [PR #21–25](https://github.com/tiertoast/HalleyMac/pulls?q=is%3Apr+is%3Amerged+0.6.0) integrate; documentazione di pubblicazione aggiornata nella PR #26.

### Implementato e verificato sul Mac mini Apple Silicon

- [x] Richieste `halley://` indipendenti, monitor Word serializzato, chiusure rapide o fuori ordine e quarta richiesta rifiutata; altri documenti Word aperti non interferiscono.
- [x] Mitigazione AppleScript `-1700/-1712`: mai interpretare l'errore come chiusura del documento; ritentare in modo limitato prima del recupero manuale.
- [x] Chiusura forzata di Word con due RTF: copie conservate e invii manuali riusciti. Standby e risveglio Mac senza perdere due sessioni attive.
- [x] Recupero dopo riavvio di HalleyMac: copie locali pendenti, incerte o senza manifest preservate e accessibili nel menu.
- [x] Per le **nuove** operazioni, identificativo minimo `UUID/host/nrec` protetto nel Portachiavi macOS, stato persistente `prepared → attempted` prima del POST. Ripresa esplicita dell'operazione originale con «Invio manuale» soltanto quando nessun invio è stato tentato; doppia verifica Word CLOSED.
- [x] Protezione da invii duplicati dopo risposte incerte; notifica nativa silenziosa soltanto con HTTP `200 + OK`; avvisi di errore invariati.
- [x] Compilazione, test offline, installazione DMG Build 20 e finestre di conferma verificate dall'autore; [installer e checksum](https://github.com/tiertoast/HalleyMac/releases/tag/v0.6.0-beta) pubblicati.

**Limite noto:** copie prodotte prima della nuova gestione Portachiavi recuperabili come RTF, ma non come operazioni remote originali. La 0.6.0 è una Beta: macOS 12.0 è il requisito dichiarato, non una garanzia di collaudo su tutte le versioni.

## 0.6.x — Hardening, compatibilità e rifinitura

Storico. Le prove di affidabilità ancora aperte sono riportate in «Stato attuale»; la compatibilità resta nella [issue #3](https://github.com/tiertoast/HalleyMac/issues/3).

### [0.6.1 Beta · Build 21](https://github.com/tiertoast/HalleyMac/releases/tag/v0.6.1-beta) — pubblicata il 13 ottobre 2026 ✅

**Pubblicata e verificata su GitHub:** integrate [PR #29](https://github.com/tiertoast/HalleyMac/pull/29) (funzionalità) e [PR #30](https://github.com/tiertoast/HalleyMac/pull/30) (Build 21 e packaging). Tag annotato `v0.6.1-beta` sul commit `cc5aa4e14406d7efdb6128c2a078e7677e2a8d25`; disponibili [DMG, checksum e note](https://github.com/tiertoast/HalleyMac/releases/tag/v0.6.1-beta). L'autore ha confermato sei suite offline, compilazione macOS, invio standard, disconnessione **prima** di chiudere Word, contatori distinti, grafica Chiaro/Scuro, archiviazione reversibile e aggiornamento delle copie dopo pulizia. [Piano test e limiti Beta](TESTPLAN_0.6.1.md).
- [x] **Disconnessione prima della chiusura Word:** copia RTF conservata, stato invio incerto e nessun retry (confermato dall'autore); test offline timeout/connessione e HTTP/ACK superati.
- [ ] **Perdita di rete durante una POST già in corso:** prova separata ancora aperta; conservare copia e stato `attempted`, mai ripetere la POST senza verifica.
- [ ] **Portachiavi negato, bloccato o non disponibile:** niente POST non protette; RTF sempre recuperabile, controlli su record Keychain obsoleti.
- [ ] **Riavvio o crash nelle fasi critiche** (prima e dopo `attempted`): nessuna duplicazione, nessuna falsa conferma di invio.
- [x] **Più browser sullo stesso ente/host:** l'autore ha già collaudato 2–3 documenti contemporanei con login separati e browser differenti.
- [ ] **Due tenant/enti Halley distinti:** verificare isolamento host/nrec **tra host differenti**, se si dispone di accesso autorizzato a un secondo ente; il caso è già coperto dai test offline.

- [x] **Avviso delle 23:50 (0.6.1):** una notifica silenziosa al massimo una volta al giorno, solo se Word è in modifica e nessuna POST è stata tentata, con casella nelle Impostazioni. **Logica offline verificata; banner reale alle 23:50 ancora da verificare.** Nessun invio automatico.
- [x] **Stati e copie locali (0.6.1):** «In modifica» e «Da verificare» su righe separate, archivio reversibile delle segnalazioni, timestamp, copia preservata, aggiornamento menu dopo «Elimina tutto» e opzione per nascondere la sezione senza cancellare file.

### Miglioramenti successivi — 0.6.2 e oltre
- [ ] **Operazione scaduta nel portale e reset a mezzanotte:** secondo l'osservazione dell'autore Halley web resetta le sessioni alle **00:00**, richiedendo un nuovo login. Non assumere validità del vecchio nrec né ripetere una POST incerta. Verificare la procedura su atti fittizi.
- [ ] **Matrice macOS/Word/browser** e controlli VoiceOver, tastiera, modalità Chiara/Scura, maggiore contrasto e riduzione della trasparenza.
- [ ] **Liquid Glass opzionale, solo dopo verifica estetica:** l'effetto aggiunto dietro ai pulsanti delle Impostazioni è stato rimosso su richiesta dell'autore; eventuali futuri utilizzi dovranno essere discreti, disponibili solo su macOS 26+ con fallback AppKit per macOS 12–25.
- [x] ~~Notifiche native per gli errori~~: valutate e scartate (vedi «Stato attuale»). Diagnostica senza URL, nrec o nomi degli atti mantenuta.
- [ ] Valutare firma Developer ID e notarizzazione Apple, mantenendo supportata la compilazione locale.

## [0.7.x — Studio di fattibilità della firma digitale](https://github.com/tiertoast/HalleyMac/issues/5) ✅ superato dalla 0.8
- [x] Flusso Windows studiato su documenti di prova autorizzati.
- [x] Middleware: OpenSC con Signum, worker PKCS#11 isolato.
- [x] Formato CAdES attached e restituzione a Halley con lo stesso multipart del plugin Windows.
- [x] PIN mai salvato né scritto nei log; firma separata dalla modifica dei documenti.

## 1.0 — Versione stabile interna
- [ ] Completare i test di regressione e le procedure di recupero.
- [ ] Documentare accessibilità, riservatezza, installazione, aggiornamento e ripristino di una versione precedente.
- [ ] Completare la verifica qualitativa per l'impiego interno previsto.

La firma digitale **non è un requisito** per la 1.0: potrà seguire un percorso indipendente se richiederà supporto del fornitore.
