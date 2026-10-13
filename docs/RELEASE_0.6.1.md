# HalleyMac 0.6.1 Beta · Build 21

**13 ottobre 2026 · [Pre-release pubblicata](https://github.com/tiertoast/HalleyMac/releases/tag/v0.6.1-beta)**

> **Affidabilità degli invii e recupero dei documenti:** la 0.6.1 perfeziona la gestione di rete interrotta, copie protette e stati del menu, senza modificare il limite di **tre documenti contemporanei**.

## Miglioramenti principali

### Invii e sicurezza

- **Esito HTTP più rigoroso:** un documento è considerato ricevuto soltanto dopo una risposta HTTPS dall'endpoint previsto con **HTTP 200 + `OK`** e senza errori di trasporto. Timeout, rete persa, HTTP inatteso, host diverso o ACK non valido mantengono **l'esito incerto**, senza ritentare automaticamente la POST.
- **Protezione anti-duplicazione:** prima di un upload, l'operazione nel Portachiavi deve essere ancora `prepared` e corrispondere a host/`nrec`; lo stato `attempted` impedisce un secondo invio della stessa operazione.
- **Messaggi più leggibili:** «Invio non confermato» distingue causa, precauzioni e possibilità di aprire la copia locale; un errore **non** implica che Halley non abbia ricevuto la POST.

### Sessioni, copie e notifiche

- **Contatori indipendenti:** il menu distingue «In modifica», «Da verificare», «Invio in corso» e «In apertura» anche quando convivono più documenti. Il numero degli slot resta separato (**max 3**).
- **Copie da verificare:** le copie RTF non confermate conservate sul Mac non implicano necessariamente un riavvio. Ogni voce mostra data/ora; si può aprire la cartella e leggere una spiegazione della segnalazione.
- **Archivio locale reversibile:** «Archivia avviso…» e «Ripristina avviso» spostano soltanto la segnalazione fra le sezioni, **non** il file e **non** la ricevuta server. L'RTF rimane protetto. Quando la copia cambia o il marker è invalido, l'avviso torna visibile.
- **Menu e Impostazioni sincronizzati:** «Elimina tutto…» aggiorna gli elenchi non appena termina lo spostamento nel Cestino; il menu verifica anche le copie alla sua apertura. Una casella permette di **mostrare/nascondere «Copie archiviate»** senza cancellare nulla.
- **Promemoria 23:50:** notifica silenziosa, massimo una volta al giorno, **solo** con un documento Word effettivamente in modifica e non ancora inviato. Disattivabile dalle Impostazioni; nessuna trasmissione programmata alle 23:59.
- **Interfaccia Impostazioni:** sezioni Aspetto, Notifiche e Documenti temporanei; pulsanti allineati, «Elimina tutto…» rosso semibold; controlli AppKit nativi senza vetro decorativo.

## Collaudi e limitazioni della Beta

L'autore ha riferito test superati su Mac Apple Silicon: suite offline, compilazione macOS, invio standard verso Halley, disconnessione **prima** della chiusura Word con RTF conservato ed esito incerto, stati simultanei nel menu, Impostazioni in Chiaro/Scuro e archiviazione/visibilità delle copie.

**Ancora da verificare separatamente:** interruzione **durante** una POST già in transito, Portachiavi negato/bloccato, operazione Halley scaduta, due enti con host distinti, banner reale alle 23:50 e compatibilità runtime con tutte le versioni macOS 12+. Il test di disconnessione prima di chiudere Word **non dimostra** il comportamento di una POST interrotta a metà.

Per invii incerti controlla il gestionale **prima** di aprire una nuova modifica. Archiviare l'avviso non conferma la ricezione e non cancella la copia.

## Installazione e piattaforma

- **Apple Silicon (`arm64`)**, target binario **macOS 12.0**; Microsoft Word per macOS richiesto.
- Firma **ad hoc**, applicazione **non notarizzata**.
- **Installer pubblicato:** [HalleyMac-0.6.1-beta-build21-arm64.dmg](https://github.com/tiertoast/HalleyMac/releases/download/v0.6.1-beta/HalleyMac-0.6.1-beta-build21-arm64.dmg) · [DMG_SHA256SUMS.txt](https://github.com/tiertoast/HalleyMac/releases/download/v0.6.1-beta/DMG_SHA256SUMS.txt) nella [pre-release `v0.6.1-beta`](https://github.com/tiertoast/HalleyMac/releases/tag/v0.6.1-beta).
- **SHA-256 riportato da GitHub per il DMG:** `8bed2b00f15530a21a2c4d76e3d716ddb29943bf52ab58f9e50fb633ee3d5682`.
- Prima dell'aggiornamento completa e chiudi tutte le operazioni Halley; non cancellare le copie RTF protette. Verifica il DMG con `shasum -a 256 -c DMG_SHA256SUMS.txt`.

**Versione precedente pubblicata:** [0.6.0 Beta Build 20](https://github.com/tiertoast/HalleyMac/releases/tag/v0.6.0-beta).

## Licenza e riconoscimenti

HalleyMac è un progetto indipendente, non affiliato né supportato ufficialmente da Halley. **PolyForm Noncommercial 1.0.0**. La firma digitale degli atti non fa parte di questa release.

**Required Notice: Copyright (c) 2026 Andrea Oregioni.**

---

# English — 0.6.1 Beta Build 21

**[Pre-release published on 13 October 2026](https://github.com/tiertoast/HalleyMac/releases/tag/v0.6.1-beta).**

**Reliability:** uploads are acknowledged only on the expected HTTPS endpoint, with HTTP `200` + `OK` and no transport error. Timeouts, dropped connections, wrong host/path, other statuses, and invalid acknowledgments remain **uncertain**. A protected Keychain record must still be `prepared` and match the tenant/operation before any upload; `attempted` prevents duplicates.

**Native experience:** clearer multi-document menu counters, better uncertain-upload messages, dated protected local copies, reversible **archive/restore notice** actions (not server acknowledgments), automatic menu refresh after deleting local copies, an opt-out toggle for the Archived copies submenu and redesigned Preferences. A once-per-day silent **23:50 reminder** appears only while an unsent Word document is still being edited, with **no forced midnight upload**.

**Author-tested:** offline suites and macOS build, normal Word-to-Halley submission, offline-at-Word-close uncertainty, simultaneous menu states, Light/Dark Preferences, copy archiving and visibility. **Not yet separately tested:** actual in-flight POST interruption, denied/locked Keychain, expired remote operation, two different Halley hosts, actual 23:50 notification and every supported macOS release.

**Platform:** Apple Silicon arm64; declared macOS deployment target 12.0; ad-hoc signed and not notarized. Installation via the [published `v0.6.1-beta` DMG](https://github.com/tiertoast/HalleyMac/releases/download/v0.6.1-beta/HalleyMac-0.6.1-beta-build21-arm64.dmg) and [SHA-256 checksum](https://github.com/tiertoast/HalleyMac/releases/download/v0.6.1-beta/DMG_SHA256SUMS.txt).

Previous release: [0.6.0 Beta Build 20](https://github.com/tiertoast/HalleyMac/releases/tag/v0.6.0-beta).

Independent, unofficial project · PolyForm Noncommercial 1.0.0.

**Required Notice: Copyright (c) 2026 Andrea Oregioni.**
