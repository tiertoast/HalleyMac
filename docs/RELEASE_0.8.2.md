# HalleyMac 0.8.2 Beta · Build 35

**Italiano** · [English](#english)

**17 dicembre 2026 · [Release](https://github.com/tiertoast/HalleyMac/releases/tag/v0.8.2-beta)**

> **Aggiornamento correttivo della 0.8.1.** La firma digitale resta quella della Build 34. Cambia il comportamento con Halley: una firma alla volta, la ricevuta del gestionale e l'avviso di nuove versioni. App universale per Apple Silicon e Intel.

## Novità

- **Una firma alla volta:** se una firma è già aperta, HalleyMac rifiuta subito la nuova richiesta e porta in primo piano la finestra aperta. Il rifiuto arriva prima di avvisare Halley, quindi il gestionale non resta in attesa di una firma che non arriverà.
- **Ricevuta di Halley:** quando il gestionale risponde «ok» all'invio delle firme, il menu «Firme CAdES recenti» mostra «Ricevuto da Halley». Se invece la risposta dichiara un errore, la firma resta «Invio incerto» e la copia firmata non viene cancellata dalla pulizia.
- **Avviso di nuova versione:** al massimo una volta al giorno HalleyMac controlla le release di questo repository. Se ne trova una più recente, lo segnala nel menu, che si limita ad aprire la pagina della release. Non invia dati di HalleyMac o di Halley (GitHub vede l'indirizzo IP, come per ogni sito) e non scarica né installa nulla. Si disattiva in Impostazioni › Aggiornamenti.
- **Diagnostica più riservata:** dei documenti scartati si salva solo la forma (dimensione e tipo di intestazione), mai il contenuto. Nella cartella «Istruzioni-firma» compaiono soltanto i nomi di chiave, funzione ed estensione noti di Halley; ogni altro nome viene ridotto alla sua lunghezza.
- **Nuovo bundle id** `io.github.tiertoast.halleymac`. Al primo avvio le impostazioni e l'ultimo certificato usato vengono ripresi dalla Build 34. macOS può chiedere di nuovo i permessi per Word e per le notifiche.
- Il registro degli eventi si chiama `halleymac.log` e viene rinominato automaticamente.
- I binari non contengono più i percorsi della macchina di build. Sono stati rimossi gli script e le opzioni del prototipo.

## Requisiti

Gli stessi della 0.8.1:
- macOS 12 o successivo; **macOS 13 o successivo per la firma**.
- Microsoft Word per macOS.
- Per la firma, **[OpenSC](https://github.com/OpenSC/OpenSC/releases)** installato in `/Library/OpenSC` e un token con il suo lettore.

## Collaudo e limiti

- **Provato dallo sviluppatore su un Mac Intel con token reale e Halley Cloud:**
  - ripresa delle impostazioni dalla Build 34;
  - firma singola;
  - firma di più file;
  - rifiuto di una seconda firma con un'altra già aperta.
- Test offline (XCTest) superati su arm64 e x86_64. La verifica del bundle universale è superata.
- **Annullamento non ancora comunicato a Halley:** se annulli una firma in HalleyMac, o se HalleyMac ne rifiuta una seconda, la pagina del gestionale può restare in attesa. Il segnale usato dal plugin di Windows non è ancora noto.
- L'app è firmata ad hoc e **non è notarizzata**: al primo avvio macOS può chiedere un'approvazione in Impostazioni di Sistema → Privacy e sicurezza.

## Installazione

1. Scarica `HalleyMac-0.8.2-beta-build35-universal.dmg` e `DMG_SHA256SUMS.txt`, poi verifica con `shasum -a 256 -c DMG_SHA256SUMS.txt`.
2. Esci da HalleyMac e trascina la nuova versione in Applicazioni, sostituendo la precedente.
3. Avvialo: le impostazioni della Build 34 vengono riprese da sole.

---

## English

> **A corrective update to 0.8.1.** Signing itself is the same as in Build 34. What changes is how HalleyMac works with Halley: one signature at a time, Halley's receipt, and new-version notices. Universal app for Apple Silicon and Intel.

### What's new
- **One signature at a time:** if a signature is already open, HalleyMac refuses a new request right away and brings the open window to the front. The refusal comes before Halley is told, so Halley does not wait for a signature that will never come.
- **Halley receipt:** when Halley answers «ok» to the signature upload, the «Firme CAdES recenti» menu shows «Ricevuto da Halley». If the answer reports an error instead, the signature stays «Invio incerto» and cleanup keeps the signed copy.
- **New-version notice:** at most once a day HalleyMac checks this repository's releases. If it finds a newer one, the menu says so, and the menu item only opens the release page. It sends no HalleyMac or Halley data (GitHub sees the IP address, like any site) and never downloads or installs anything. You can turn it off in Preferences › Aggiornamenti.
- **More private diagnostics:** for a rejected document, only its shape is kept (size and header type), never its content. The «Istruzioni-firma» folder shows only the key, function and extension names Halley is known to use; any other name is reduced to its length.
- **New bundle id** `io.github.tiertoast.halleymac`. On first launch, preferences and the last certificate used are carried over from Build 34. macOS may ask again for the Word and notification permissions.
- The event log is now called `halleymac.log` and is renamed automatically.
- The binaries no longer contain paths from the build machine. Prototype scripts and options have been removed.

### Requirements
The same as 0.8.1:
- macOS 12 or later; **macOS 13 or later for signing**.
- Microsoft Word for macOS.
- For signing, **[OpenSC](https://github.com/OpenSC/OpenSC/releases)** installed in `/Library/OpenSC` and a token with its reader.

### Testing and limits
- **Tested by the developer on an Intel Mac with a real token and Halley Cloud:**
  - preferences carried over from Build 34;
  - single signature;
  - multi-file signing;
  - a second signature refused while another one was open.
- Offline XCTest suites pass on arm64 and x86_64. Universal bundle verification passes.
- **Cancellation is not yet reported to Halley:** if you cancel a signature in HalleyMac, or HalleyMac refuses a second one, the Halley page may keep waiting. The signal the Windows plugin uses is not yet known.
- The app is ad-hoc signed and **not notarized**: on first launch, macOS may ask for approval in System Settings → Privacy & Security.

### Installation
1. Download `HalleyMac-0.8.2-beta-build35-universal.dmg` and `DMG_SHA256SUMS.txt`, then check them with `shasum -a 256 -c DMG_SHA256SUMS.txt`.
2. Quit HalleyMac and drag the new version to Applications, replacing the old one.
3. Launch it: your Build 34 preferences are carried over automatically.
