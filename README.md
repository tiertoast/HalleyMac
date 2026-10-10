# HalleyMac

**Italiano (predefinito)** · [English](README.en.md)

Client sperimentale e **non ufficiale** per l'integrazione di applicazioni web Halley con macOS. Il repository è privato.

> **Versione di riferimento: 0.4.6 Beta.** Il flusso è stato verificato su documenti di prova autorizzati in due enti distinti. Non è un prodotto ufficiale Halley né un'applicazione pronta per la distribuzione generale.

> **Anteprima in sviluppo: 0.5.0 Beta**, nel [ramo feature/0.5-ui](https://github.com/tiertoast/HalleyMac/pull/8). La 0.4.6 rimane l'ultima versione collaudata con Word e Halley. La 0.5 aggiunge icona cometa, menu, Informazioni, Impostazioni e gestione protetta delle copie temporanee. Il collaudo manuale della 0.5 non è ancora completo.

## Funzionalità

- Riceve gli indirizzi personalizzati `halley://` utilizzati dal gestionale.
- Convalida il file di istruzioni e scarica il documento RTF via HTTPS.
- Apre il documento in Microsoft Word per macOS.
- Riconosce la chiusura dello **specifico documento**, anche senza modifiche, e invia automaticamente l'RTF al server.
- Mantiene il comando di invio manuale se il monitoraggio di Word non può completare l'operazione.

**Ambito:** HalleyMac riconosce automaticamente i sottodomini diretti `nomeente.halleyas.com`, senza elenchi fissi di Comuni. Per sicurezza, istruzioni, download e upload devono riferirsi allo stesso host e alla struttura prevista dei documenti. La compatibilità con ogni installazione Halley non è garantita.

## Requisiti

- macOS e Microsoft Word per Mac. La matrice delle versioni compatibili è ancora in fase di verifica.
- Per la compilazione locale: Xcode con SDK macOS e toolchain Swift compatibili.
- Accesso autorizzato all'ambiente Halley.
- Autorizzazione di macOS per controllare Word, quando richiesta.

## Compilazione e installazione

Per compilare sul Mac con Xcode, chiudere HalleyMac e lanciare dalla cartella del progetto:

```bash
bash ./install.sh
```

Lo script compila, installa `/Applications/HalleyMac.app` e registra il protocollo `halley://`. Può richiedere la password di amministratore. Non disattivare globalmente Gatekeeper: la firma è ad-hoc e l'app **non è notarizzata** da Apple.

Per compilare senza installare:

```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer bash ./build.sh
```

**Senza Xcode sul Mac di destinazione:** utilizzare [la build tramite GitHub Actions](docs/BUILD_WITH_GITHUB_ACTIONS.md).

## Test di sviluppo (offline)

```bash
swiftc HalleyCore.swift HalleyDocumentStore.swift Tests/CoreTests.swift -o /tmp/halley-core-tests
/tmp/halley-core-tests
```

Per controllare il monitoraggio Word, senza contattare Halley:

```bash
./test-word-monitor.sh
```

## Note operative

- Salvare sul documento RTF originale, evitando «Salva con nome». Anche la chiusura senza modifiche invia il file originale.
- La risposta HTTP `OK` conferma la ricezione dal server, non necessariamente tutte le operazioni applicative successive: verificare il testo nel gestionale quando necessario.
- Se l'esito dell'invio è incerto, verificare prima su Halley per evitare duplicazioni.
- I documenti temporanei locali potrebbero contenere dati riservati: gestirli secondo le regole dell'ente.
- Non allegare a Issues documenti, registrazioni HAR/SAZ o credenziali.

## Documentazione

- [Roadmap](docs/ROADMAP.md) · [English](docs/ROADMAP.en.md)
- [Piano di test Mac mini / MacBook](docs/TESTPLAN.md) · [English](docs/TESTPLAN.en.md)
- [Sicurezza e segnalazioni](SECURITY.md) · [English](SECURITY.en.md)
- [Cronologia delle versioni](CHANGELOG.md) · [English](CHANGELOG.en.md)
- [Build con GitHub Actions](docs/BUILD_WITH_GITHUB_ACTIONS.md) · [English](docs/BUILD_WITH_GITHUB_ACTIONS.en.md)

Non è attualmente concessa una licenza per la ridistribuzione. Non inserire nel repository eseguibili o librerie di Halley/Bit4id, installatori proprietari, certificati, log riservati o documenti amministrativi.
