# HalleyMac

**Italiano** · [English](README.en.md)

**Client macOS indipendente per documenti Word e firma CAdES negli ambienti web Halley.**

**Versione corrente su `main`: HalleyMac 0.8.0 · Build 26 · arm64 (Daily Driver privato).**
Firma CAdES con Signum 0.7 Beta e **OpenSC**, una sola finestra per certificato/PIN e consenso «Firma e carica». Il ciclo Halley Cloud → firma → restituzione è stato verificato dallo sviluppatore sulla Build 26. Nessuna nuova release pubblicata.

- App principale macOS 12+; firma Signum **macOS 13+**. Bundle ID separato dalla 0.7: `it.local.halleymac.signum08`.
- Worker PKCS#11 isolato, certificati idonei e vincolo DER, snapshot immutabile, verifica CMS e registro anti-reinvio. PIN esclusivamente locale; nessun retry automatico.
- [Compilazione completa, dipendenze, test e rollback della Build 26](docs/BUILD_26.md). [Contratto Signum/OpenSC](docs/SIGNUM_MIGRATION_0.8.md).

**Ultima release storica pubblicata: 0.6.1 Beta · Build 21** — [Scarica il DMG](https://github.com/tiertoast/HalleyMac/releases/download/v0.6.1-beta/HalleyMac-0.6.1-beta-build21-arm64.dmg) · [Checksum SHA-256](https://github.com/tiertoast/HalleyMac/releases/download/v0.6.1-beta/DMG_SHA256SUMS.txt) · [Note di rilascio](docs/RELEASE_0.6.1.md)

**Novità 0.6.1:** conferme di invio più rigorose, **stato separato dei documenti**, archiviazione reversibile degli avvisi, menu sempre aggiornato dopo la pulizia, **promemoria delle 23:50 solo con Word da inviare** e Impostazioni riorganizzate.

**Confermato dalla 0.6.0:** fino a **3 documenti Halley simultanei** e ripresa manuale dell'operazione originale dopo riavvio, se nessuna POST è stata tentata. [Versione precedente: 0.6.0 Beta · Build 20](https://github.com/tiertoast/HalleyMac/releases/tag/v0.6.0-beta).

> **Compatibilità:** Build 21 per **Apple Silicon**; il target dichiarato è macOS 12.0, ma non tutte le versioni 12+ sono state collaudate. App firmata ad hoc e **non notarizzata**. Un test con rete disconnessa prima della chiusura Word è passato; restano da testare Portachiavi negato e disconnessione durante una POST già in corso.


HalleyMac collega il protocollo `halley://` al flusso di modifica in **Microsoft Word per macOS**. Gestisce l'apertura del documento, ne monitora la chiusura e trasmette al gestionale il file RTF salvato, anche quando non sono state apportate modifiche.

> **Progetto non ufficiale.** HalleyMac è sviluppato in modo indipendente, non è affiliato né ufficialmente supportato da Halley. È distribuito come **Beta** per ambienti autorizzati; non è garantita la compatibilità con tutte le installazioni. Il sorgente è concesso secondo [PolyForm Noncommercial 1.0.0](LICENSE): la disponibilità pubblica del codice non autorizza usi commerciali.

## Funzionalità Word mantenute dalla 0.6.1 Beta

### Integrazione con Halley e Word

- Gestione nativa degli indirizzi `halley://` provenienti dal browser.
- Convalida delle istruzioni e download dell'RTF tramite HTTPS.
- Apertura automatica del documento in Microsoft Word.
- Rilevamento della chiusura **del documento interessato**, senza chiudere Word o gli altri file aperti.
- Invio automatico dell'RTF salvato al server, **anche se il documento non è stato modificato**.
- Fino a **3 sessioni di modifica contemporanee**, con monitoraggio Word, RTF locale e invio indipendenti.
- Recupero dopo riavvio di HalleyMac: copia locale conservata e **invio manuale dell'operazione originale** soltanto quando non risulta già tentata una POST, tramite identificativo protetto nel Portachiavi.
- Comando di invio manuale disponibile anche quando il monitoraggio Word non completa l'operazione; gli invii incerti non vengono ripetuti automaticamente.
- Supporto ai sottodomini diretti `nomeente.halleyas.com` senza liste predefinite di enti. Richieste e caricamenti sono vincolati allo **stesso host** e ai percorsi convalidati.

### Interfaccia nativa macOS

- Icona originale a forma di **cometa**, simbolo monocromatico nella barra dei menu e stati **Pronto / Modifica / Invio / Intervento necessario**.
- Menu per controllare l'invio automatico, aprire la copia locale, accedere alle impostazioni e consultare il registro diagnostico.
- Aspetto **Automatico (come macOS) / Chiaro / Scuro**, con preferenza persistente.
- Finestre **Informazioni** e **Impostazioni** dedicate, con crediti e collegamento al progetto.
- **Accessibilità migliorata:** nomi/suggerimenti VoiceOver per i controlli, focus da tastiera Tab/Maiusc-Tab, stato accessibile della cometa e contrasto migliorato dei testi secondari.
- Installer **DMG** con sfondo spaziale Retina, icona standard del volume e trascinamento in Applicazioni.
- **Notifiche native macOS** di ricezione confermata, silenziose, abilitate di default e disattivabili dalle Impostazioni (previa autorizzazione di macOS).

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

HalleyMac è un'app della **barra dei menu**: normalmente non compare nel Dock. Sono supportate fino a **3 richieste simultanee**; la compatibilità con ogni variante di Halley, con due ambienti contemporanei e con la firma digitale **non è garantita** in questa Beta.

## Installazione della release storica 0.6.1

Per Build 26 seguire [le istruzioni dedicate](docs/BUILD_26.md); il DMG sotto non contiene Signum/OpenSC.

1. Apri la [Release 0.6.1 Beta — Build 21](https://github.com/tiertoast/HalleyMac/releases/tag/v0.6.1-beta) e scarica **`HalleyMac-0.6.1-beta-build21-arm64.dmg`** e **`DMG_SHA256SUMS.txt`**. Verifica con `shasum -a 256 -c DMG_SHA256SUMS.txt` dalla stessa cartella.
2. Completa e chiudi le sessioni Word/Halley eventualmente in corso, poi esci da HalleyMac.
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
# Installer: artifacts/HalleyMac-0.6.1-beta-build21-arm64.dmg
```

Test offline del protocollo e della gestione dei documenti:

```bash
bash ./scripts/test_0.6.1.sh
```

**GitHub Actions è configurato per l'avvio manuale:** i push e le Pull Request non attivano compilazioni macOS. Lo sviluppo e il packaging locale non consumano minuti Actions.

## Licenza e diritti

HalleyMac è un progetto **source-available**, non open source secondo la definizione OSI. Il codice sorgente e le risorse originali del progetto sono distribuiti sotto **[PolyForm Noncommercial 1.0.0](LICENSE)**, con [avviso di copyright obbligatorio](NOTICE). La licenza consente gli usi non commerciali previsti dalle sue condizioni, compreso l'uso da parte di istituzioni governative; consente modifiche e distribuzioni nei limiti previsti dalla licenza.

**L'utilizzo commerciale non è autorizzato automaticamente**: una software house che intenda incorporare, commercializzare o distribuire commercialmente il codice deve ottenere un'autorizzazione scritta separata dal titolare dei diritti. Il semplice fatto che il repository sia consultabile o che il DMG sia gratuito non comporta concessioni ulteriori. Gli eventuali contributi di terzi sono soggetti ai rispettivi diritti.

Il progetto non è affiliato, approvato o supportato da Halley. I nomi e i marchi di terzi appartengono ai rispettivi titolari. La licenza del progetto non attribuisce diritti sul software proprietario di terzi.

## Supporto e sviluppo

Per segnalare un problema o proporre un miglioramento, usa le [GitHub Issues](https://github.com/tiertoast/HalleyMac/issues/new/choose). Consulta le [attività in corso](https://github.com/tiertoast/HalleyMac/issues) e la [roadmap](docs/ROADMAP.md) prima di aprirne una nuova. **Non pubblicare credenziali, URL Halley attivi o documenti reali.** Per problemi di sicurezza seguire le [istruzioni di segnalazione riservata](SECURITY.md).

Le Pull Request seguono le [linee guida sui contributi](CONTRIBUTING.md); il progetto è *source-available* sotto licenza noncommercial, non open source OSI.

## Documentazione

- [Note di rilascio Build 21](docs/RELEASE_0.6.1.md)
- [Note di rilascio Build 20](docs/RELEASE_0.6.0.md)
- [Note di rilascio Build 19](docs/RELEASE_0.5.2.md)
- [Note di rilascio Build 18](docs/RELEASE_0.5.1_BUILD18.md)
- [Cronologia delle versioni](CHANGELOG.md) · [English](CHANGELOG.en.md)
- [Roadmap](docs/ROADMAP.md) · [English](docs/ROADMAP.en.md)
- [Piano di verifica e regressione](docs/TESTPLAN.md) · [English](docs/TESTPLAN.en.md)
- [Compilazione facoltativa con GitHub Actions](docs/BUILD_WITH_GITHUB_ACTIONS.md) · [English](docs/BUILD_WITH_GITHUB_ACTIONS.en.md)
- [Sicurezza e segnalazioni](SECURITY.md) · [English](SECURITY.en.md)
- [Licenza PolyForm Noncommercial 1.0.0](LICENSE) · [Copyright e avvisi](NOTICE)
- [Contributi](CONTRIBUTING.md) · [English](CONTRIBUTING.en.md)
- [Checklist di pubblicazione](docs/PUBLICATION_CHECKLIST.md) · [English](docs/PUBLICATION_CHECKLIST.en.md)
- [Supporto](SUPPORT.md) · [Regole della comunità](CODE_OF_CONDUCT.md)

**Riservatezza:** i documenti temporanei possono contenere dati amministrativi o personali. Utilizzare soltanto account e documenti autorizzati. Non inserire nel repository o nelle segnalazioni credenziali, file RTF, catture HAR/SAZ, certificati o componenti proprietari di Halley/Bit4id.

**Sviluppato da Andrea Oregioni · [@tiertoast](https://github.com/tiertoast)**
