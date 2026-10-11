# HalleyMac

**Italiano** · [English](README.en.md)

**Client macOS indipendente per la modifica dei documenti RTF negli ambienti web Halley.**

**Versione pubblicata: 0.5.0 Beta · Build 16** — [Scarica l'installer DMG](https://github.com/tiertoast/HalleyMac/releases/download/v0.5.0-beta/HalleyMac-0.5.0-beta-arm64.dmg) · [Note di rilascio](https://github.com/tiertoast/HalleyMac/releases/tag/v0.5.0-beta)

> **Ramo di sviluppo 0.5.1 Beta (Build 17):** notifiche native di ricezione confermata (attive di default e silenziose), icona standard del volume DMG e manutenzione del codice. **Non ancora collaudato né pubblicato**; la versione stabile di riferimento rimane la 0.5.0. Consultare il [piano di verifica](docs/TESTPLAN.md).

HalleyMac collega il protocollo `halley://` al flusso di modifica in **Microsoft Word per macOS**. Gestisce l'apertura del documento, ne monitora la chiusura e trasmette al gestionale il file RTF salvato, anche quando non sono state apportate modifiche.

> **Progetto non ufficiale.** HalleyMac è sviluppato in modo indipendente, non è affiliato né ufficialmente supportato da Halley. È distribuito come **Beta** per ambienti autorizzati; non è garantita la compatibilità con tutte le installazioni. Il repository è privato e non concede attualmente una licenza di ridistribuzione.

## Funzionalità della 0.5.0 Beta

### Integrazione con Halley e Word

- Gestione nativa degli indirizzi `halley://` provenienti dal browser.
- Convalida delle istruzioni e download dell'RTF tramite HTTPS.
- Apertura automatica del documento in Microsoft Word.
- Rilevamento della chiusura **del documento interessato**, senza chiudere Word o gli altri file aperti.
- Invio automatico dell'RTF salvato al server, **anche se il documento non è stato modificato**.
- Comando di invio manuale disponibile come recupero quando il monitoraggio non riesce a completare l'operazione.
- Supporto ai sottodomini diretti `nomeente.halleyas.com` senza liste predefinite di enti. Richieste e caricamenti sono vincolati allo **stesso host** e ai percorsi convalidati.

### Interfaccia nativa macOS

- Icona originale a forma di **cometa**, simbolo monocromatico nella barra dei menu e stati **Pronto / Modifica / Invio / Intervento necessario**.
- Menu per controllare l'invio automatico, aprire la copia locale, accedere alle impostazioni e consultare il registro diagnostico.
- Aspetto **Automatico (come macOS) / Chiaro / Scuro**, con preferenza persistente.
- Finestre **Informazioni** e **Impostazioni** dedicate, con crediti e collegamento al progetto.
- Installer **DMG** con sfondo spaziale Retina e trascinamento in Applicazioni.

### Documenti temporanei e sicurezza

- Conservazione configurabile: **1, 7 o 30 giorni, oppure Mai** (predefinito: 7 giorni).
- Registro persistente dello stato delle sessioni e verifica **SHA-256** rispetto al documento inviato.
- Pulizia automatica e manuale limitata ai documenti con ricezione confermata e impronta coerente: copie pendenti, incerte, modificate successivamente o non classificate rimangono protette.
- Comando separato **«Elimina tutto…»**, con doppia conferma: sposta le copie locali nel Cestino. L'operazione è bloccata durante attività Halley o con Word aperto.
- Registro diagnostico a eventi per individuare eventuali problemi senza condividere i contenuti dei documenti.

## Requisiti

- **Mac con processore Apple Silicon** e **macOS 12.0 o successivo**.
- **Microsoft Word per macOS** installato.
- Accesso autorizzato a un ambiente Halley compatibile e collegamento HTTPS.
- Autorizzazione di macOS all'automazione di Word, quando richiesta.

HalleyMac è un'app della **barra dei menu**: normalmente non compare nel Dock. Il supporto a richieste simultanee, a ogni variante del gestionale e alla firma digitale **non è garantito** in questa Beta.

## Installazione

1. Apri la [Release 0.5.0 Beta](https://github.com/tiertoast/HalleyMac/releases/tag/v0.5.0-beta) e scarica **`HalleyMac-0.5.0-beta-arm64.dmg`**.
2. Chiudi eventuali istanze di HalleyMac già aperte.
3. Apri il DMG e trascina **HalleyMac** nella cartella **Applicazioni**; sostituisci la versione precedente se richiesto.
4. Avvia HalleyMac da Applicazioni e autorizza il controllo di Word quando macOS lo richiede.
5. Quando HalleyMac è attivo, usa la **cometa nella barra dei menu** per aprire Impostazioni, Informazioni o il registro diagnostico.

**Firma e Gatekeeper:** l'app è firmata **ad-hoc** e **non notarizzata da Apple**. Al primo avvio potrebbe essere necessaria un'approvazione esplicita in **Impostazioni di Sistema → Privacy e sicurezza**. Non disattivare globalmente Gatekeeper.

## Flusso di lavoro

1. Da un ambiente Halley autorizzato, apri la funzione di modifica del documento.
2. Il browser passa a HalleyMac l'indirizzo `halley://`.
3. HalleyMac convalida la richiesta, scarica il documento e lo apre in Word.
4. Modifica e **salva sul file RTF originale** (non usare «Salva con nome»); quindi chiudi il documento in Word.
5. HalleyMac rileva la chiusura e invia l'RTF a Halley. Se necessario, dal menu è disponibile **«Invia documento salvato a Halley…»**.

Un'eventuale risposta HTTP `OK` indica la ricezione da parte del server; per le operazioni importanti, verifica il contenuto finale nel gestionale. In caso di esito incerto, controlla Halley **prima** di tentare un nuovo invio.

## Sviluppo locale

Per compilare dal sorgente è richiesto **Xcode** con toolchain Swift e SDK macOS. Dalla cartella del progetto:

```bash
bash ./build.sh
# Applicazione generata: dist/HalleyMac.app
```

Per compilare e installare direttamente in `/Applications`:

```bash
bash ./install.sh
```

Per creare localmente il DMG dopo la compilazione (richiede Python **3.9+** e accesso a PyPI per le dipendenze isolate):

```bash
bash ./scripts/build_dmg.sh artifacts
# Installer: artifacts/HalleyMac-0.5.1-beta-arm64.dmg
```

Test offline del protocollo e della gestione dei documenti:

```bash
xcrun swiftc HalleyCore.swift HalleyDocumentStore.swift Tests/CoreTests.swift -o /tmp/halley-core-tests
/tmp/halley-core-tests
```

**GitHub Actions è configurato per l'avvio manuale:** i push e le Pull Request non attivano compilazioni macOS. Lo sviluppo e il packaging locale non consumano minuti Actions.

## Documentazione

- [Cronologia delle versioni](CHANGELOG.md) · [English](CHANGELOG.en.md)
- [Roadmap](docs/ROADMAP.md) · [English](docs/ROADMAP.en.md)
- [Piano di verifica e regressione](docs/TESTPLAN.md) · [English](docs/TESTPLAN.en.md)
- [Compilazione facoltativa con GitHub Actions](docs/BUILD_WITH_GITHUB_ACTIONS.md) · [English](docs/BUILD_WITH_GITHUB_ACTIONS.en.md)
- [Sicurezza e segnalazioni](SECURITY.md) · [English](SECURITY.en.md)

**Riservatezza:** i documenti temporanei possono contenere dati amministrativi o personali. Utilizzare soltanto account e documenti autorizzati. Non inserire nel repository o nelle segnalazioni credenziali, file RTF, catture HAR/SAZ, certificati o componenti proprietari di Halley/Bit4id.

**Sviluppato da Andrea Oregioni · [@tiertoast](https://github.com/tiertoast)**
