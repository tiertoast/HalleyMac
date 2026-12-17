<div align="center">
  <p><img src="docs/assets/halleymac-readme-icon.svg" alt="HalleyMac — la cometa" width="182" height="182"></p>
  <h1>HalleyMac</h1>
  <p><strong>Il gestionale dei Comuni, anche sul Mac.</strong></p>
  <p>Client macOS non ufficiale per <strong>Halley</strong>, il software web per Comuni ed enti locali:<br>
  modifica dei documenti in Word e firma digitale, dalla barra dei menu.</p>
  <p>
    <a href="LICENSE"><img alt="Licenza: PolyForm Noncommercial 1.0.0" src="https://img.shields.io/badge/license-PolyForm%20NC%201.0.0-4A2FA0?style=flat-square&amp;labelColor=1B1F4A"></a>
    <a href="docs/BUILD_26.md"><img alt="Swift e AppKit" src="https://img.shields.io/badge/built%20with-Swift%20%2B%20AppKit-4A2FA0?style=flat-square&amp;labelColor=1B1F4A"></a>
    <a href="#requisiti"><img alt="macOS 12+, firma macOS 13+" src="https://img.shields.io/badge/platform-macOS%2012%2B-4A2FA0?style=flat-square&amp;labelColor=1B1F4A"></a>
    <a href="#requisiti"><img alt="Apple Silicon e Intel" src="https://img.shields.io/badge/architecture-Apple%20Silicon%20%7C%20Intel-4A2FA0?style=flat-square&amp;labelColor=1B1F4A"></a>
  </p>
  <p>
    <a href="https://github.com/tiertoast/HalleyMac/releases/tag/v0.8.2-beta"><img alt="Release 0.8.2 Beta Build 35" src="https://img.shields.io/badge/release-0.8.2%20Beta%20%7C%20Build%2035-4A2FA0?style=flat-square&amp;labelColor=1B1F4A"></a>
    <a href="docs/SIGNUM_MIGRATION_0.8.md"><img alt="Firma CAdES con PKCS#11" src="https://img.shields.io/badge/signing-CAdES%20%C2%B7%20PKCS%2311-4A2FA0?style=flat-square&amp;labelColor=1B1F4A"></a>
  </p>
  <p><strong><a href="https://github.com/tiertoast/HalleyMac/releases/tag/v0.8.2-beta">Scarica HalleyMac 0.8.2 Beta — Build 35</a></strong><br>
  <a href="docs/ROADMAP.md">Roadmap</a> · <a href="CHANGELOG.md">Novità</a> · <a href="docs/BUILD_26.md">Compilazione</a> · <a href="README.en.md">English</a></p>
</div>

---

## Cos'è

**Halley** è la suite di gestionali per la pubblica amministrazione locale sviluppata da **Halley Informatica**, software house di Matelica (MC) attiva dal 1979 e presente in tutta Italia. Comuni, unioni di Comuni e altri enti la usano dal browser per protocollo, atti e determine, contabilità, tributi e gli altri servizi dell'ente. Alcune operazioni, come modificare un testo in Word o firmare digitalmente un documento, passano per un plugin locale pensato per Windows.

**HalleyMac** svolge quel ruolo su macOS. Vive nella barra dei menu e risponde alle richieste `halley://` che il gestionale manda dal browser. Fa due cose distinte:

- **Modifica dei documenti in Word.** Quando in Halley apri un testo da modificare, HalleyMac lo scarica e lo apre in Microsoft Word. Alla chiusura del documento rimanda a Halley il file salvato.
- **Firma digitale.** Quando in Halley firmi uno o più documenti, HalleyMac apre la propria finestra: scegli il certificato del token, confermi il PIN e i file firmati (`.p7m`, CAdES) tornano al gestionale.

> Progetto indipendente: HalleyMac non è affiliato né supportato da Halley Informatica. «Halley» è citato solo per indicare il software con cui HalleyMac lavora.

## Versione attuale: 0.8.2 Beta · Build 35

App universale per Apple Silicon e Intel. Novità rispetto alla 0.8.1: una firma alla volta senza lasciare Halley in attesa, ricevuta «Ricevuto da Halley» nel menu delle firme, avviso di nuova versione (disattivabile) e diagnostica più riservata. [Tutte le novità](CHANGELOG.md).

> **Collaudo:** modifica in Word e firma provate dallo sviluppatore con Halley Cloud su un Mac mini Apple Silicon e su un Mac Intel, con token reale: firma singola, attesa lunga prima della conferma e firma di più file. App firmata ad hoc e non notarizzata.

## Funzionalità

### Modifica in Word
- Apertura del documento in Microsoft Word e invio automatico alla chiusura, anche se non è stato modificato.
- Fino a **3 documenti contemporanei**, ciascuno seguito in modo indipendente.
- Copie locali protette: se Word si chiude male, l'invio non riesce o HalleyMac viene riavviato, il documento resta recuperabile e si può inviare a mano dal menu. Un invio dall'esito incerto non viene mai ripetuto da solo.
- Notifica silenziosa quando Halley conferma la ricezione; promemoria alle 23:50 se un documento è ancora aperto.

### Firma digitale
- Firma **CAdES** (`.p7m`) con smart card o token tramite **OpenSC**, con il motore di firma di [Signum](https://github.com/tiertoast/Signum).
- Una sola finestra per certificato, PIN e consenso «Firma e carica»; il PIN inserito in Halley viene riusato e non viene mai salvato.
- **Cofirma** di documenti già firmati.
- **Firma di più file insieme** (fino a 10): una conferma, firme in sequenza, un solo invio a Halley.
- Ogni firma viene verificata prima dell'invio; una copia resta nel menu «Firme CAdES recenti».

### App e riservatezza
- Cometa nella barra dei menu con lo stato del lavoro; aspetto Chiaro, Scuro o Automatico; supporto VoiceOver e tastiera.
- Richieste accettate solo dal dominio dell'ente (`nomeente.halleyas.com`) e solo via HTTPS.
- Pulizia delle copie locali dopo 1, 7 o 30 giorni (o mai), solo per i documenti di cui Halley ha confermato la ricezione.
- Registro diagnostico senza indirizzi, nomi di documenti o PIN.
- Avviso nel menu quando esce una nuova versione su GitHub, al massimo una volta al giorno; si disattiva nelle Impostazioni.

## Requisiti

- Mac **Apple Silicon o Intel** con macOS 12 o successivo; per la firma **macOS 13 o successivo**.
- **Microsoft Word per macOS**, per la modifica dei documenti.
- Per la firma: smart card o token con il relativo lettore e **[OpenSC](https://github.com/OpenSC/OpenSC/releases)** installato in `/Library/OpenSC`, della stessa architettura del Mac (l'installer ufficiale è universale).
- Accesso autorizzato a un ambiente Halley.

## Installazione

1. Scarica dalla [release 0.8.2 Beta](https://github.com/tiertoast/HalleyMac/releases/tag/v0.8.2-beta) il DMG e `DMG_SHA256SUMS.txt`, poi verifica con `shasum -a 256 -c DMG_SHA256SUMS.txt`.
2. Chiudi eventuali documenti Halley aperti in Word ed esci dalla versione precedente di HalleyMac.
3. Trascina **HalleyMac** in **Applicazioni** e avvialo. Al primo avvio macOS può chiedere un'approvazione in **Impostazioni di Sistema → Privacy e sicurezza**, perché l'app non è notarizzata: non disattivare Gatekeeper.
4. Consenti a HalleyMac di controllare Word quando macOS lo chiede.
5. Per firmare, installa OpenSC e collega il token prima di avviare la firma da Halley.

## Come si usa

**Modificare un documento:** in Halley avvia la modifica del testo. Il documento si apre in Word: modificalo, **salvalo con «Salva»** (non «Salva con nome») e chiudilo. HalleyMac lo rimanda a Halley. Se qualcosa va storto, dal menu della cometa usa «Invia documento salvato a Halley…».

**Firmare:** in Halley seleziona uno o più documenti, scegli la firma `p7m (CAdES)`, inserisci il PIN e conferma. Nella finestra di HalleyMac controlla certificato e documenti e premi «Firma e carica».

Una risposta `OK` di Halley conferma la ricezione; per gli atti importanti controlla comunque il risultato nel gestionale, e in caso di esito incerto verifica **prima** di riprovare.

## Sviluppo

`build.sh` da solo produce un'app senza motore di firma: la build completa richiede Signum al commit fissato e le dipendenze native, con `scripts/build_signum_0.8.py`. Istruzioni, test (`scripts/test_all.sh`, arm64 e x86_64) e ripristino in [docs/BUILD_26.md](docs/BUILD_26.md). La build è solo locale; i test offline girano anche su GitHub a ogni Pull Request (solo arm64).

## Licenza

HalleyMac è **source-available** sotto **[PolyForm Noncommercial 1.0.0](LICENSE)**, con [avviso di copyright](NOTICE): non è open source secondo la definizione OSI. Sono consentiti gli usi non commerciali previsti dalla licenza, compreso l'uso da parte di enti pubblici. **L'uso commerciale richiede un'autorizzazione scritta** del titolare dei diritti. I nomi e i marchi di terzi appartengono ai rispettivi titolari.

## Supporto e documentazione

- Problemi e proposte: [GitHub Issues](https://github.com/tiertoast/HalleyMac/issues/new/choose), dopo aver guardato la [roadmap](docs/ROADMAP.md). Vulnerabilità: [segnalazione riservata](SECURITY.md).
- [Novità](CHANGELOG.md) · [Roadmap](docs/ROADMAP.md) · [Piano di verifica](docs/TESTPLAN.md) · [Contributi](CONTRIBUTING.md) · [Supporto](SUPPORT.md) · [Regole della comunità](CODE_OF_CONDUCT.md)
- Note di rilascio: [0.8.2](docs/RELEASE_0.8.2.md) · precedenti: [0.8.1](docs/RELEASE_0.8.1.md) · [0.6.1](docs/RELEASE_0.6.1.md) · [0.6.0](docs/RELEASE_0.6.0.md) · [0.5.2](docs/RELEASE_0.5.2.md) · [0.5.1](docs/RELEASE_0.5.1_BUILD18.md)

**Riservatezza:** non pubblicare in issue o nel repository credenziali, URL `halley://` attivi, documenti reali, catture HAR/SAZ, certificati o componenti proprietari.

**Sviluppato da Andrea Oregioni · [@tiertoast](https://github.com/tiertoast)**
