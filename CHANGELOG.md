## [0.4.6-beta] — 9 ottobre 2026

- Supporto ai sottodomini diretti `*.halleyas.com` senza elenco fisso di Comuni.
- Download, conferma e upload vincolati allo stesso ambiente e al percorso del documento.
- Compilazione AppleScript indipendente dalla presenza di Word sul runner GitHub.
- Verificato su due enti distinti, utilizzando lo stesso Mac e browser, uno alla volta: modifica, salvataggio, chiusura e registrazione sul gestionale riusciti.
- Client indipendente e non ufficiale, ancora Beta; operazioni contemporanee non verificate.

# Cronologia delle versioni

**Italiano** · [English](CHANGELOG.en.md)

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
