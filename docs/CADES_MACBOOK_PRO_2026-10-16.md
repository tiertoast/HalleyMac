# HalleyMac CAdES sul MacBook Pro — 16 ottobre 2026

Ambiente locale sperimentale, Apple Silicon. Nessuna release, push o GitHub Action.
Nessuna firma di documenti, POST Halley, lettura di PIN o enumerazione di token/certificati eseguita durante la preparazione.

## Provenienza

- Repository completo: `~/Developer/HalleyMac`, branch locale `experimental/cades-signum-0.7`.
- Base remota ed export: `f99e2f1d79cecd77ebfcd4d4e205fe84b51fb179`.
- I 20 file nuovi/diversi dell'export sono stati ricostruiti sopra la base, senza applicare le patch storiche. Le copie in `HalleyMac-Indagine` restano intatte.
- `CADES_RECONSTRUCTION_2026-10-16.json` conserva gli hash della base e dell'export per ciascun file importato.
- Signum recuperato da `https://github.com/tiertoast/Signum`, commit `be84a1e44f3b0bbe41bee9a2f46dbed36342ab70`, in `~/Developer/Signum`. Non si presume che coincida con la revisione usata sul Mac mini.
- L'app completa contiene `Contents/Resources/CAdESBuildProvenance.json` con impronte dei sorgenti effettivamente compilati e revisione Signum.
- Identificativo della build locale: **0.7.0, build 22**, nome visualizzato “HalleyMac CAdES sperimentale”. È un identificativo locale, non una release pubblicata.

## Dipendenze verificate

- Host arm64, Xcode selezionato in `/Applications/Xcode.app/Contents/Developer`, Swift 6.4.
- HalleyMac: target arm64/macOS 12; helper Signum: arm64/macOS 13. Per usare CAdES serve quindi macOS 13+.
- SignumCore e CPKCS11 sono compilati dai sorgenti Signum; SwiftPM non dichiara dipendenze remote.
- Il provider realmente richiesto dal bridge rimane `/Library/bit4id/pkcs11/libbit4xpki.dylib`, presente con slice arm64.
- OpenSC è presente in `/Library/OpenSC`; `lib/opensc-pkcs11.so` include arm64. Il bridge **non** sostituisce Bit4id con OpenSC.
- `/usr/bin/openssl` (LibreSSL 3.3.6) espone `cms`, usato da Signum per la verifica. Nessun token è stato caricato per questo controllo.

## Diagnostica HTTP

La POST rimane `https://<host>/HH0:HHSHBROW.HBL`; multipart, metadati Keychain, claim e anti-retry sono quelli dell'export. Restano 60 s per la richiesta, 90 s per la risorsa, cap di ricezione 64 KiB e redirect rifiutati.

Un JSON privato per ciascun completamento viene scritto in:
`~/Library/Logs/HalleyMac/CAdES-HTTP/response-<UUID-casuale>.json`.
Cartella 0700, file 0600; il writer rifiuta symlink. Il menu sperimentale “Apri diagnostica HTTP CAdES” apre la cartella. Il registro eventi generale riceve soltanto `cades.http_diagnostic.saved` o `cades.http_diagnostic.failed`.

Campi: timestamp UTC, durata monotona in millisecondi, status, stato della ricezione, byte ricevuti/bufferizzati, superamento limite, status del redirect rifiutato, categoria/codice URLError, esito classificato e riuscita del salvataggio dello stato.

Header consentiti: Content-Type normalizzato a un insieme chiuso, charset normalizzato, Content-Length numerico, Content-Encoding normalizzato e sola presenza di Location. Cookie, Authorization, Location completo, host, nrec e header arbitrari non vengono registrati.

Il body **non è salvato come testo libero**: si ispezionano al massimo i primi 4096 byte e si emettono soltanto parole complete da una lista chiusa di termini generici di esito; tutto il resto diventa `[redacted]`. La sintesi è limitata a 64 elementi. Body vuoto, non disponibile e ispezione troncata sono distinti. Non vengono salvati digest del body, documenti o certificati. Questa scelta può occultare il messaggio specifico del server: la sintesi è un'indicazione diagnostica, non una copia della risposta né una ricevuta applicativa.

HTTP 200 con errore applicativo simulato, come anche HTTP 200 vuoto, rimane `httpAcceptedUnverified`. La diagnostica non introduce parsing di ACK, cancellazioni o retry. I file firmati rimangono conservati.

## Test e ricompilazione locale

```bash
cd ~/Developer/HalleyMac
bash scripts/test_cades_development_0.7.sh
bash scripts/build_cades_development_0.7.sh
bash scripts/install_cades_development_0.7.sh
```

Non usare `install.sh` per questa prova: ricompila la build ordinaria senza abilitare CAdES.
Il nuovo installer richiede una build completa con helper e provenienza sperimentale, conserva una copia ZIP verificata della versione precedente in `private/installation-backup`, installa e imposta l'associazione senza avviare l'app o aprire un URL.

Suite offline verificate: regressioni Word 0.6.1, firma/parser/multipart, input locale, validazione Signum, stato/upload simulato, receipt policy, transport policy, mapping ritorno, coordinator URLProtocol, diagnostica privata, arg8, percorsi server e nome dinamico.

Nel coordinator sono verificati 200 con errore applicativo fittizio, 200 vuoto, 201/204/302/500, timeout, risposta eccessiva, fallimenti di persistenza, consenso e integrità, blocco del secondo invio. Il redirect è verificato come risposta 302 e chiamando direttamente il vero delegate con un task mai avviato: URLProtocol non completa in modo affidabile una redirezione rifiutata. Nessun socket o server di test è usato.

Una fixture esportata di `CAdESArg8ZeroIntegrationTests` passava `.p7m` come PDF sorgente e falliva nel parser. Il test è stato corretto per verificare il rifiuto; il resolver non è stato cambiato.

## Preparazione della prova reale

L'associazione `halley://` viene verificata con `Tools/ConfigureHalleyProtocol.swift`, interrogando LaunchServices senza aprire URL. L'app non viene avviata durante l'installazione.

Dopo successiva autorizzazione esplicita dell'utente:
1. Avviare esclusivamente `/Applications/HalleyMac.app` e identificare 0.7.0/build 22 nelle Informazioni.
2. Usare un ambiente Halley autorizzato e un documento fittizio, senza modificare configurazioni cloud.
3. Avviare la firma dal gestionale solo quando autorizzata; l'helper richiede selezione del certificato e PIN locale.
4. La restituzione richiede un secondo consenso separato nell'app. Non autorizzarla prima del consenso alla POST reale.
5. Dopo il tentativo, consultare il JSON sanitizzato e verificare manualmente il contenitore restituito dal gestionale. Il solo 200 non dimostra l'acquisizione.
6. In caso di esito incerto non ripetere l'invio e non azzerare il Keychain. Cercare prima un riscontro lato ricevitore.

La nuova firma ad-hoc può comportare una richiesta macOS per accedere allo stato Keychain già protetto dalla precedente app. Non sono stati letti o resettati record per anticiparla.

## Risultato della preparazione

Build completa compilata e installata in `/Applications/HalleyMac.app`: 0.7.0/build 22, HalleyMac e helper arm64. Firma ad-hoc verificata con `codesign --verify --deep --strict`; tutti i file installati confrontati tramite SHA-256 con la build. Il controllo effettivo LaunchServices ha confermato `halley:// -> /Applications/HalleyMac.app` senza aprire URL. L'app è rimasta chiusa.

Archivio della stabile sostituita, verificato prima della sostituzione:
`~/Developer/HalleyMac/private/installation-backup/HalleyMac-before-CAdES-20261016-213551.zip` (fuori dal versionamento).

Le sette suite previste sono passate (18 eseguibili di test offline); dopo gli ultimi cambi alla diagnostica è stata rieseguita con successo la suite di ritorno/diagnostica. `git diff --check` passa. `main` coincide con `origin/main`; tutte le modifiche sono locali sul branch sperimentale, senza commit o push. Il rapporto JSON `CADES_LOCAL_VALIDATION_2026-10-16.json` conserva le impronte dei binari installati.
