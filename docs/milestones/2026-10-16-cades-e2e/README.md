# Milestone privata: HalleyMac 0.7 CAdES, 16 ottobre 2026

Prima prova end-to-end riuscita su MacBook Pro: firma Signum, restituzione
al gestionale Halley Cloud e download dal gestionale del `.p7m`, verificato
con InfoCamere SIGN DESKTOP come firma integra e valida, CAdES-BASIC.
La POST ha ricevuto HTTP 200, risposta completa di 4 byte, sintesi sanitizzata
`ok`. L'esito del download e della verifica indipendente è stato riferito
dall'utente; questa archiviazione non ripete la firma o la POST reale.

Rimane aperta la differenza di visualizzazione della verifica nel gestionale
rispetto a Windows: intestazione del firmatario, messaggio di verifica positiva
e data della firma da PC non compaiono nello stesso modo. La causa non è stata
isolata. Questa milestone sperimentale non dichiara risolto tale problema e non
costituisce una release stabile. Il solo HTTP 200 resta `httpAcceptedUnverified`;
non sono cambiati endpoint, multipart, Keychain, blocco dei reinvii o `fdele`.

## Build esatta e provenienza

Versione 0.7.0, build 22, arm64, firma ad-hoc, non notarizzata. CAdES richiede
macOS 13+ per l'helper, anche se l'app principale dichiara macOS 12.
Il bundle originale installato è stato copiato prima di ogni test e senza
ricompilazione o rifirma; coincide file per file con `dist/HalleyMac.app` e con
gli hash registrati nella validazione precedente alla prova reale.

`app-manifest.json` identifica tutti i file della build esatta.
`CAdESBuildProvenance.json` è la copia invariata della provenienza interna:
il suo `halley_base_commit` è 196af7f53e7551b39ddf46ef82b944591d3392f2 (`f99e2f1d79cecd77ebfcd4d4e205fe84b51fb179` nella storia originale, valore registrato nel JSON),
perché al momento della compilazione le modifiche erano ancora locali.
Tutti i 30 hash HalleyMac e i 14 hash Signum coincidono con i sorgenti salvati.
Gli altri input di compilazione (AppleScript, asset, licenze) sono inclusi
nel commit e nell'archivio sorgenti; la provenienza interna originale non
conteneva i loro hash separati e non è stata riscritta retroattivamente.

`dependencies.json` conserva commit, licenze, toolchain e impronte dei runtime.
Signum è esattamente `be84a1e44f3b0bbe41bee9a2f46dbed36342ab70`, working tree
pulita; lo snapshot dei suoi sorgenti e il bundle Git sono allegati alla
prerelease HalleyMac, così la conservazione non dipende dalla disponibilità
futura del repository Signum. Non viene modificato né pubblicato Signum.
Il bridge usa Bit4id PKCS#11; OpenSC era presente ma non sostituisce Bit4id.
Middleware e librerie di sistema non vengono redistribuiti.

## Verifiche del salvataggio

- Audit stato, diff, untracked e ignorati: 13 file modificati e 19 nuovi
  prima dell'aggiunta dei materiali della milestone. Snapshot privato di
  patch, untracked e bundle conservato localmente; nessun reset o clean.
- Gitleaks su sorgenti candidati e cronologia locale: nessun segreto rilevato
  (511 commit HalleyMac e 87 Signum esaminati). La scansione finale segnala
  quattro falsi positivi: hash SHA-256 di sorgenti Keychain e log di scansione,
  verificati sui file corrispondenti. Controllo di URL e tipi di file: fixture sintetiche,
  nessun documento firmato, credenziale, dump Keychain o log reale incluso.
- Sette suite offline HalleyMac superate, 18 eseguibili: includono errore
  applicativo con HTTP 200, risposta vuota, timeout, redirect rifiutato,
  limite di risposta, persistenza, consenso, integrità e blocco del reinvio.
- Signum: 15 test superati. Ricompilazione locale completa arm64 riuscita
  in una copia separata, firma ad-hoc verificata.
- La ricompilazione non è identica byte per byte: differiscono i due Mach-O,
  la provenienza (timestamp/base Git) e CodeResources. Si documenta la
  ricostruibilità dai sorgenti, non una build deterministica. Gli artefatti
  distribuiti contengono invece i byte originali della prova riuscita.
- Nessuna GitHub Action avviata; i tre workflow esistenti hanno soltanto
  `workflow_dispatch`. `main` resta a 4562d6c76e53638ceb1209d9a4c4c47f7dc85ce4.

## Recupero e ricostruzione

Verificare `SHA256SUMS.txt` prima dell'uso. ZIP e DMG contengono la stessa app
originale. Lo ZIP usa ordinamento, timestamp e permessi fissi, senza
compressione: il suo contenuto binario è riproducibile dalla build preservata.
Il DMG è un contenitore di comodità e non è dichiarato deterministico.
Non sono inclusi documenti, screenshot, log di sessione o stato del Portachiavi.

Per rigenerare lo ZIP dalla app estratta (Python 3.9+ su macOS):

```sh
python3 scripts/package_cades_milestone.py \
  --app /percorso/HalleyMac.app \
  --manifest docs/milestones/2026-10-16-cades-e2e/app-manifest.json \
  --output /cartella-nuova/HalleyMac-0.7.0-cades-e2e-20261016-arm64.zip
```

Per ricompilare in una cartella separata, estrarre i due archivi sorgenti,
affiancare `HalleyMac` e `Signum`, usare la toolchain documentata, installare
il middleware Bit4id separatamente ed eseguire:

```sh
cd HalleyMac
bash scripts/test_cades_development_0.7.sh
SIGNUM_SOURCE_DIR=../Signum bash scripts/build_cades_development_0.7.sh
```

Non eseguire l'installer per recuperare soltanto i file. I bundle Git allegati
conservano anche i riferimenti necessari a `git rev-parse HEAD`; un archivio
sorgenti privo di `.git` va inizializzato o recuperato dal relativo bundle
prima dello script di build. La provenienza di una nuova build sarà nuova;
per recuperare la build della prova usare ZIP o DMG originali.
