# HalleyMac 0.8.1 Beta · Build 34

**Italiano** · [English](#english)

**Dicembre 2026 · [Release](https://github.com/tiertoast/HalleyMac/releases/tag/v0.8.1-beta)**

> **La prima release con la firma digitale.** Oltre alla modifica dei documenti in Word, HalleyMac firma in CAdES (`.p7m`) con smart card o token i documenti che Halley gli chiede di firmare, anche più di uno alla volta, e li restituisce al gestionale. App universale per Apple Silicon e Intel.

## Novità

### Firma digitale
- **Firma CAdES** con smart card o token tramite OpenSC, con il motore di firma di [Signum](https://github.com/tiertoast/Signum): firma attached RSA/SHA-256, verificata prima dell'invio.
- **Una sola finestra** per scegliere il certificato, confermare il PIN e autorizzare «Firma e carica». Il PIN inserito in Halley viene riusato; non viene mai salvato né scritto nei log.
- **Cofirma** di documenti `.p7m` già firmati.
- **Firma di più file insieme:** selezionando più documenti in Halley, HalleyMac controlla prima tutte le destinazioni, chiede una sola conferma, firma i documenti in sequenza (si ferma al primo errore) e li restituisce con un solo invio. Fino a 10 documenti per volta.
- **Il gestionale non va più in timeout durante la firma:** HalleyMac avvisa subito Halley di aver preso in carico la richiesta, come il plugin di Windows, e la pagina attende anche se confermi la firma dopo qualche minuto.
- Se il token non è collegato, un messaggio chiaro e il pulsante «Riprova», senza riscaricare il documento. L'ultimo certificato usato è già selezionato.
- Menu **«Firme CAdES recenti»**: documento, data, esito, Mostra nel Finder, Apri in Signum. Le copie in `Firme-CAdES` seguono la durata scelta nelle Impostazioni.
- Un invio di firme non viene mai ripetuto da solo: un blocco nel Portachiavi lo impedisce anche dopo un riavvio.

### App
- **Universale:** un solo DMG per Mac Apple Silicon e Intel.
- Nuova icona della cometa in stile Liquid Glass e finestra Informazioni animata.
- La modifica dei documenti in Word resta quella della 0.6.1.

## Requisiti
- macOS 12 o successivo; **macOS 13 o successivo per la firma**.
- Microsoft Word per macOS, per la modifica dei documenti.
- Per la firma: smart card o token con lettore e **[OpenSC](https://github.com/OpenSC/OpenSC/releases)** installato in `/Library/OpenSC`, della stessa architettura del Mac. OpenSC non è incluso nel DMG. Versione collaudata: OpenSC 0.27.1 di sviluppo (ramo `main`), installer universale.

## Collaudo e limiti di questa Beta
- **Provato dallo sviluppatore su Mac mini Apple Silicon (macOS 27) con Halley Cloud:** modifica in Word, firma singola, cofirma e firma di due documenti insieme dal protocollo.
- **Intel: la firma con un token reale non è ancora stata provata.** Su un Mac Intel sono verificati avvio, download del documento e riconoscimento del token mancante. Chi usa un Mac Intel lo fa in anteprima: in caso di problemi apri una issue.
- La firma di più file con allegati `.p7m` del protocollo oggi si ferma lato Halley, prima di arrivare a HalleyMac.
- **Se annulli la firma in HalleyMac**, la pagina di Halley può restare in attesa: non c'è ancora un modo per comunicare l'annullamento al gestionale. Prima di annullare conviene chiudere la scheda del gestionale; ricaricarla fa uscire dalla sessione.
- La firma di più file non è stata ancora riprovata con la Build 34 (funzionava con la Build 33).
- App firmata ad hoc e **non notarizzata**: al primo avvio macOS può chiedere un'approvazione in Impostazioni di Sistema → Privacy e sicurezza.
- Test offline (XCTest) superati su arm64 e x86_64; verifica del bundle universale superata.

## Installazione
1. Scarica `HalleyMac-0.8.1-beta-build34-universal.dmg` e `DMG_SHA256SUMS.txt`, poi verifica con `shasum -a 256 -c DMG_SHA256SUMS.txt`.
2. Esci dalla versione precedente di HalleyMac e trascina la nuova in Applicazioni.
3. Per firmare, installa OpenSC e collega il token.

Il bundle id è `it.local.halleymac.signum08`: le impostazioni della 0.6.1 non vengono riprese.

---

## English

> **The first release with digital signatures.** Besides editing documents in Word, HalleyMac signs in CAdES (`.p7m`) with a smart card or token the documents Halley asks it to sign, even several at once, and returns them to Halley. Universal app for Apple Silicon and Intel.

### What's new
- **CAdES signing** with a smart card or token through OpenSC, using the [Signum](https://github.com/tiertoast/Signum) signing engine: attached RSA/SHA-256 signatures, verified before upload.
- **One window** to pick the certificate, confirm the PIN and authorize “Firma e carica”. The PIN typed in Halley is reused; it is never stored or logged.
- **Co-signing** of already signed `.p7m` documents.
- **Signing several files at once:** when several documents are selected in Halley, HalleyMac checks every destination first, asks for one confirmation, signs the documents in sequence (stopping at the first error) and returns them in a single upload. Up to 10 documents at a time.
- **Halley no longer times out while signing:** HalleyMac tells Halley right away that it has taken the request, like the Windows plugin, so the page keeps waiting even if you confirm the signature minutes later.
- Clear message and «Riprova» (retry) when no token is connected, without downloading the document again; last used certificate preselected.
- **«Firme CAdES recenti»** menu; copies in `Firme-CAdES` follow the retention chosen in Preferences.
- A signature upload is never repeated on its own: a Keychain lock prevents it, even after a restart.
- **Universal** DMG for Apple Silicon and Intel; new Liquid Glass comet icon and animated About window. Word editing is unchanged from 0.6.1.

### Requirements
- macOS 12 or later; **macOS 13 or later for signing**.
- Microsoft Word for macOS, for document editing.
- For signing: a smart card or token with a reader and **[OpenSC](https://github.com/OpenSC/OpenSC/releases)** in `/Library/OpenSC`, matching the Mac's architecture. OpenSC is not bundled. Tested with OpenSC 0.27.1 development build (`main`), universal installer.

### Testing and limits of this Beta
- **Developer-tested on an Apple Silicon Mac mini (macOS 27) with Halley Cloud:** Word editing, single signature, co-signing and signing two protocol documents at once.
- **Intel: signing with a real token has not been tested yet.** Launch, document download and the missing-token message are verified on an Intel Mac. Intel use is a preview: please open an issue if something goes wrong.
- Multi-file signing of protocol `.p7m` attachments currently stops inside Halley, before reaching HalleyMac.
- **If you cancel signing in HalleyMac**, the Halley page may keep waiting: there is no way yet to tell the gestionale about the cancellation. Close the gestionale tab before cancelling; reloading it logs you out.
- Multi-file signing has not been retested with Build 34 (it worked with Build 33).
- Ad-hoc signed and **not notarized**: macOS may ask for approval in System Settings → Privacy & Security on first launch.
- Offline XCTest suites pass on arm64 and x86_64; universal bundle verification passes.

### Installation
1. Download `HalleyMac-0.8.1-beta-build34-universal.dmg` and `DMG_SHA256SUMS.txt`, then check them with `shasum -a 256 -c DMG_SHA256SUMS.txt`.
2. Quit the previous HalleyMac and drag the new one to Applications.
3. To sign, install OpenSC and plug in the token.

The bundle id is `it.local.halleymac.signum08`: 0.6.1 preferences are not carried over.
