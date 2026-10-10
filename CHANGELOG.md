# Cronologia delle versioni

**Italiano** · [English](CHANGELOG.en.md)

## [0.5.0-beta] — Anteprima in sviluppo (non rilasciata)

- Identità grafica cometaria originale e simbolo monocromatico per la barra dei menu.
- Menu macOS con stato di modifica/invio, accesso ai documenti, diagnostica e avviso all'uscita.
- Finestra Informazioni compatta (700 × 420 pt) in due pannelli, con cometa originale statica, centrata e immersa in una nebulosa blu-viola.
- Distribuzione via DMG personalizzato 600 × 400 pt con sfondo spaziale Retina, freccia arrotondata, applicazione e collegamento Applicazioni, oltre allo ZIP.
- Aspetto Automatico / Chiaro / Scuro persistente: menu, Informazioni e Impostazioni coerenti con macOS.
- Impostazioni di conservazione 1/7/30 giorni o mai, pulizia manuale con conferma.
- Registro persistente delle sessioni e confronto SHA-256 con i file inviati.
- Protezione delle copie non confermate, modificate o appartenenti a versioni precedenti.
- Build automatica e test offline; collaudo manuale con Word/gestionale ancora necessario.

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

**Verifica:** il flusso con modifiche e quello senza modifiche sono stati confermati su Mac mini. Rimangono da verificare la compatibilità con altri Mac e versioni di Word e i percorsi di recupero dagli errori.
