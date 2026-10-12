# HalleyMac 0.5.2 Beta — Build 19

**Aggiornamento accessibilità per macOS · 12 ottobre 2026**

**Italiano** · [English](#english)

> **Novità principale:** navigazione da tastiera e supporto VoiceOver migliorati, mantenendo l'interfaccia e il flusso Word/Halley della precedente 0.5.1 Beta Build 18.

## Novità

### Accessibilità e tastiera
- **VoiceOver:** nomi e descrizioni più chiari per i controlli di **Informazioni** e **Impostazioni**, inclusi collegamenti GitHub/Licenza, preferenze di aspetto e conservazione, notifiche e azioni sui documenti temporanei.
- **Focus da tastiera:** ordine esplicito per la navigazione **Tab / Maiusc-Tab** nelle finestre, senza ridisegnare l'interfaccia.
- **Barra dei menu:** la cometa espone a VoiceOver uno stato aggiornato durante le operazioni, senza divulgare nomi di documenti o URL dei gestionali.
- **Leggibilità:** contrasto migliorato per alcuni testi secondari; l'illustrazione decorativa della cometa è esclusa dalla navigazione assistiva.

### Continuità con la versione precedente
Restano invariati il protocollo `halley://`, il flusso **apertura RTF → Microsoft Word → salvataggio e chiusura → invio a Halley**, il recupero manuale, la tutela delle copie temporanee e le notifiche di ricezione confermata. **La gestione di più documenti Halley simultanei non è ancora supportata**: è prevista in una successiva milestone di affidabilità.

## Compatibilità e collaudo
- **Architettura:** Apple Silicon (`arm64`); non è disponibile un installer Intel.
- **Target di compilazione:** macOS **12.0 o successivo**, verificato nel binario Mach-O. Il target non equivale a un collaudo su tutte le versioni macOS.
- **Ambiente verificato dall'autore:** Mac mini Apple Silicon con **macOS 27.0.1** e Microsoft Word. Confermati apertura, finestra Informazioni, impostazioni, VoiceOver, navigazione Tab/Maiusc-Tab, temi Automatico/Chiaro/Scuro, installazione dal DMG e flusso Word/Halley su documento autorizzato.
- **Versione:** `0.5.2` · **Build 19**. Questo aggiornamento sostituisce la 0.5.1 Beta Build 18 per le nuove installazioni, una volta completata la pubblicazione.

## Download e installazione
- **DMG per Apple Silicon:** [HalleyMac-0.5.2-beta-build19-arm64.dmg](https://github.com/tiertoast/HalleyMac/releases/download/v0.5.2-beta/HalleyMac-0.5.2-beta-build19-arm64.dmg)
- **Checksum:** [DMG_SHA256SUMS.txt](https://github.com/tiertoast/HalleyMac/releases/download/v0.5.2-beta/DMG_SHA256SUMS.txt)

Verificare entrambi i file nella stessa cartella:
```bash
shasum -a 256 -c DMG_SHA256SUMS.txt
```

Chiudere la versione precedente di HalleyMac, aprire il DMG e trascinare **HalleyMac.app** in **Applicazioni**, confermando la sostituzione. L'app appare nella **barra dei menu** (icona della cometa), non normalmente nel Dock.

**Sicurezza:** app firmata *ad-hoc*, **non notarizzata** da Apple. Al primo avvio macOS potrebbe richiedere l'autorizzazione in **Impostazioni di Sistema → Privacy e sicurezza**. Non disabilitare globalmente Gatekeeper. Autorizzare l'automazione di Microsoft Word quando richiesto.

## Licenza e attribuzione
**[PolyForm Noncommercial License 1.0.0](https://polyformproject.org/licenses/noncommercial/1.0.0/)**. Codice *source-available*, non open source secondo la definizione OSI. L'uso commerciale non è automaticamente autorizzato. `LICENSE` e `NOTICE` sono inclusi nell'applicazione.

**Required Notice: Copyright (c) 2026 Andrea Oregioni.**

**Progetto indipendente e non ufficiale:** non affiliato, approvato o supportato da Halley. Usare esclusivamente documenti e ambienti autorizzati.

---

## English

**macOS accessibility update · October 12, 2026**

> **Main improvement:** better keyboard and VoiceOver support without changing the familiar interface or the Word/Halley workflow from 0.5.1 Beta Build 18.

### What's new
- **VoiceOver:** clearer names and help for **About** and **Preferences** controls, including GitHub/License links, appearance, document retention, notifications and temporary-document actions.
- **Keyboard navigation:** explicit **Tab / Shift-Tab** focus order without an interface redesign.
- **Menu bar:** the comet's accessibility label reflects operational status without exposing document titles or tenant URLs.
- **Readability:** improved contrast on selected secondary labels; the decorative comet image no longer interrupts assistive navigation.

### Unchanged behavior
The `halley://` protocol, **RTF → Microsoft Word → save/close → Halley upload** workflow, manual upload fallback, local document safeguards and successful-upload notifications remain unchanged. **Concurrent Halley document editing is not yet supported**; it is planned for a later reliability milestone.

### Compatibility and validation
- **Apple Silicon (`arm64`)** only; no Intel installer.
- **Declared minimum:** macOS **12.0**, checked against the executable's Mach-O deployment target. Not all macOS versions have been tested.
- **Author-tested environment:** Apple Silicon Mac mini running **macOS 27.0.1**, with Microsoft Word. The author reports successful application launch, About/Preferences, VoiceOver, Tab/Shift-Tab, appearance themes, DMG-based installation and an authorized Word/Halley round trip.
- **Bundle version:** `0.5.2`, **Build 19**.

### Download
- [Apple Silicon DMG — Build 19](https://github.com/tiertoast/HalleyMac/releases/download/v0.5.2-beta/HalleyMac-0.5.2-beta-build19-arm64.dmg)
- [SHA-256 checksums](https://github.com/tiertoast/HalleyMac/releases/download/v0.5.2-beta/DMG_SHA256SUMS.txt)

With both files in the same folder, run `shasum -a 256 -c DMG_SHA256SUMS.txt`. Quit the previous app, mount the DMG and drag HalleyMac to **Applications**. HalleyMac runs from the **menu bar**, not normally the Dock.

**Security:** ad-hoc signed, **not notarized**. macOS may require approval under **System Settings → Privacy & Security**. Do not disable Gatekeeper globally. Grant Microsoft Word automation permission if prompted.

### License and attribution
**[PolyForm Noncommercial License 1.0.0](https://polyformproject.org/licenses/noncommercial/1.0.0/)** — *source-available*, not OSI-defined open source. Commercial use is not automatically permitted. `LICENSE` and `NOTICE` are bundled with the app.

**Required Notice: Copyright (c) 2026 Andrea Oregioni.**

Independent, unofficial project. Not affiliated with, endorsed by or supported by Halley. Use authorized documents and environments only.
