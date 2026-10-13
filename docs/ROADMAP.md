# Roadmap di HalleyMac

**Italiano** · [English](ROADMAP.en.md)

La **[0.5.2 Beta · Build 19](https://github.com/tiertoast/HalleyMac/releases/tag/v0.5.2-beta)** è la versione attualmente consigliata, dedicata all'accessibilità VoiceOver e alla navigazione da tastiera. La [0.5.1 Beta Build 18](https://github.com/tiertoast/HalleyMac/releases/tag/v0.5.1-beta.1) resta disponibile come versione precedente. Manteniamo la compatibilità con il protocollo Halley e verifichiamo gli aggiornamenti localmente.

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

## 0.6.0 — Compatibilità e affidabilità ([#3](https://github.com/tiertoast/HalleyMac/issues/3), [#4](https://github.com/tiertoast/HalleyMac/issues/4))

### Avvio 0.6.0 — sessioni indipendenti (prima tranche, in revisione)
- [x] Creato un registro **Foundation-only** con fino a **3 sessioni** distinte, identificatore UUID e transizioni esplicite: preparazione, modifica, invio, intervento necessario, esito incerto.
- [x] Implementato il rifiuto di richieste/atti duplicati nello stesso ambiente, anche durante un esito incerto; isolamento tra host Halley autorizzati. Nessun reinvio automatico dopo un POST incerto.
- [x] Introdotti test offline per limiti, duplicati, sessioni multi-ente, transizioni non valide e completamenti fuori ordine.
- [ ] **Collegare il registro al controller macOS**, eliminando lo stato globale unico di `main.swift`: una richiesta/monitor Word/invio per ogni sessione.
- [ ] Aggiungere nel menu la gestione di più documenti e recuperi individuali, senza mostrare URL o numeri di pratica.
- [ ] Verificare con Halley autorizzato che il portale supporti effettivamente più handshake e upload sovrapposti; controllare separatamente i suoi eventuali messaggi di timeout.
- [ ] Collaudo sul Mac con due/tre documenti, due ambienti, chiusura fuori ordine, upload incerto, Word terminato e regressione a documento singolo.

**Prima tranche:** registro di sessioni e test integrati tramite PR #21. La **0.5.2 Beta Build 19** rimane la Release distribuita (un solo documento alla volta); il controller multi-documento sviluppato successivamente è ancora in fase pre-release.

### Seconda tranche 0.6.0 — Controller multi-documento (collaudato su Mac mini, non pubblicato)
- [x] Collegato il registro al controller macOS: una richiesta `halley://`, un file RTF privato e un'identità UUID per ogni operazione; fino a 3 documenti.
- [x] Monitor Word con un tracker OPEN/CLOSED per documento, interrogazioni AppleScript serializzate e invii POST indipendenti anche in ordine diverso da quello di apertura.
- [x] Menu per-documento con numerazione stabile e azioni **Mostra copia**, **Invia manualmente** e **Libera sessione dopo verifica**; nessun host, nrec o nome di atto nell'interfaccia.
- [x] Blocchi di sicurezza su documenti duplicati, invii incerti e riavvii automatici del POST; file locali protetti come in 0.5.2.
- [x] Compilazione, installazione e test su Mac mini: fino a 3 RTF simultanei, salvataggi/chiusure in ordine variabile, operazioni ravvicinate, altri file Word aperti; corretta restituzione degli atti. Dopo la mitigazione -1700, l'errore non è stato più riprodotto in numerosi test dell'autore.
- [x] Quarta richiesta rifiutata; recupero con invio manuale riuscito durante la prova iniziale con errore -1700. La seconda modifica dello stesso atto è impedita dal portale Halley (protezione interna non collaudata end-to-end).
- [x] Chiusura forzata di Word con due documenti in modifica: due avvisi indipendenti, copie locali conservate e invii manuali conclusi correttamente su entrambi gli atti (test dell'autore, 13/10/2026).
- [ ] Restano da provare: perdita rete/POST incerto, permessi Automazione revocati, due tenant distinti, riavvio di HalleyMac durante attività e timeout del portale; verificare la correttezza degli invii senza duplicazioni.
- [x] Prima fase del recupero dopo riavvio su branch dedicato: scansione sicura delle copie locali pendenti/incerte/non classificate e menu per aprire le cartelle senza eseguire POST o ricostruire credenziali/tenant/nrec. Le copie legate a sessioni attive sono escluse dall'elenco.
- [ ] Collaudo su Mac del recupero dopo riavvio con due sessioni pendenti: verifica del menu, dell'accesso alle copie e dell'assenza di upload automatici. La ripresa automatica della sessione di rete **non è supportata** e non va dedotta dalla sola presenza del file.
- [ ] Verificare che il portale tolleri richieste sovrapposte; considerare separatamente un'eventuale ripresa sicura delle operazioni solo con una futura soluzione che preservi privacy e impedisca invii duplicati.

**Versione pubblica invariata:** 0.5.2 Beta Build 19. Il flusso simultaneo principale è stato collaudato su Mac mini; prima della Release 0.6.0 restano da completare i test di recupero e guasto.


### Quarta tranche 0.6.0 — Ripresa manuale dell'operazione originale (PR sperimentale)
- [x] Associazione protetta `UUID + host Halley + nrec` nel **Portachiavi macOS**, senza credenziali, URL del file, testo RTF o dati di atti nel manifest locale.
- [x] Stato di invio monotono `prepared → attempted` persistito **prima** di qualunque POST del documento; se il processo termina, un esito dubbio non puo' autorizzare un secondo upload.
- [x] Per le sole copie pendenti con operazione valida mai tentata, nuovo comando «Dopo verifica: completa invio originale…», conferma esplicita dell'utente e doppio controllo CLOSED di Word.
- [x] Manifest locale segnato `uncertain` prima del trasferimento, ACK locale soltanto con risposta HTTP 200 + OK, nessun retry se rete o server non confermano.
- [x] Test offline di validazione, serializzazione e stato tentato non reversibile; controlli esistenti mantenuti.
- [ ] **Collegamento end-to-end ancora non dimostrato**: Mac mini, due schede Halley nuove ancora in attesa, uscita e riavvio app, conferma Word chiuso, completamento manuale distinto, **verifica che il portale esca dall'attesa** e mostri il contenuto giusto.
- [ ] Collaudi di guasto (perdita rete durante POST, Portachiavi negato, crash dopo `attempted`, due tenant, sessione Halley scaduta) prima del merge e della Release 0.6.0.
- [ ] Le copie create con le versioni precedenti **non** contengono host/nrec nel Portachiavi, quindi non sono recuperabili con questo nuovo comando; si conserva solo il RTF locale.

**Non pubblicato:** la PR di ripresa e' sperimentale. La versione ufficiale rimane 0.5.2 Beta Build 19.





- [ ] Verificare e documentare le combinazioni supportate di macOS, Word e browser.
- [ ] Gestire in sicurezza richieste simultanee o sovrapposte (la Beta gestisce un solo invio in sospeso).
- [ ] Recuperare da blocchi di Word, interruzioni di rete, riavvii e risposte incerte, senza invii duplicati.
- [ ] Valutare separatamente le notifiche native di errore senza alterare gli avvisi di recupero esistenti ([#2](https://github.com/tiertoast/HalleyMac/issues/2)).
- [ ] Ampliare i test e gli strumenti di recupero per il ciclo di vita dei documenti temporanei.
- [ ] Migliorare la gestione dei diversi ambienti Halley autorizzati senza indebolire la convalida di host e percorsi.
- [ ] Migliorare test, documentazione e packaging; valutare firma Developer ID e notarizzazione Apple. Le build locali restano supportate.

## [0.7.x — Studio di fattibilità della firma digitale](https://github.com/tiertoast/HalleyMac/issues/5)
- [ ] Studiare il flusso Windows originale su documenti fittizi autorizzati.
- [ ] Verificare il middleware smart card / Bit4id sulle versioni macOS previste.
- [ ] Definire i formati PDF/CAdES/PAdES e la restituzione sicura a Halley.
- [ ] Non conservare PIN o chiavi private; separare la firma dalla modifica dei documenti.

## 1.0 — Versione stabile interna
- [ ] Completare i test di regressione e le procedure di recupero.
- [ ] Documentare accessibilità, riservatezza, installazione, aggiornamento e ripristino di una versione precedente.
- [ ] Completare la verifica qualitativa per l'impiego interno previsto.

La firma digitale **non è un requisito** per la 1.0: potrà seguire un percorso indipendente se richiederà supporto del fornitore.
