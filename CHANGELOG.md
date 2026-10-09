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
