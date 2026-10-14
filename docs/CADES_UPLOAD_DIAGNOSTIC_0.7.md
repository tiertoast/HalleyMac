# CAdES 0.7 — Diagnostica sicura del protocollo di restituzione

**Stato:** analisi locale; nessuna POST CAdES implementata, nessun ACK applicativo dimostrato.

## Evidenze Windows (14/10/2026)

- firma_digitale.exe produce il .p7m; HPlugin_2.exe lo legge, poi lo cancella dal disco. Questo NON dimostra che Halley Web lo riceva.
- Stringhe nel plugin indicano file-%d, destinazione-%d, nrec e possibile zipfirma. Non sono ancora noti indice, destinazione e condizione zipfirma per la firma singola.
- Il SAZ analizzato (20 sessioni: 13 POST, 5 CONNECT, 2 GET) non dimostra alcun upload multipart .p7m. **Copertura traffico plugin non verificata**.
- HTTP 200 + OK non dimostra ancora un ACK applicativo della firma.

## Analisi locale Fiddler SAZ

**Non condividere il SAZ originale:** può contenere PIN o credenziali. Utilizzare Python 3 standard sulla macchina dove è conservato l'archivio.

macOS:

    python3 Tools/SignatureUploadForensics/analyze_saz.py "/percorso/cattura.saz"

Windows PowerShell:

    py -3 Tools/SignatureUploadForensics/analyze_saz.py "C:\percorso\cattura.saz"

Stampa esclusivamente tipo di richiesta, categoria endpoint, nomi dei campi nrec / zipfirma / file-N / destinazione-N e codice HTTP; **mai** URL, host, cookie, PIN, valori, body, nomi documento o risposta. Non scrive file e non usa rete.

Se non compare alcun multipart file-N, Fiddler potrebbe non aver intercettato il plugin. Non modificare proxy/certificati TLS senza un piano separato.

## Prima della POST sperimentale

1. Identificare su Windows, con firma fittizia autorizzata, lo schema effettivo multipart, indice, destinazione e condizioni zipfirma, senza esportare valori.
2. Identificare il segnale che sblocca il portale e l'ACK applicativo.
3. Solo dopo: trasporto vincolato a tenant/nrec, SHA-256 del .p7m ricontrollato, attempted scritto e riletto dal Portachiavi PRIMA della POST, una sola richiesta e mai retry dopo timeout/esito incerto.
4. Testare offline, poi una singola prova reale con consenso esplicito.

Non alterare bridge Word 0.6.1 o Signum. Nessuna GitHub Action.
