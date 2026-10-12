# HalleyMac 0.5.1 Beta — Build 18

**Aggiornamento correttivo di compatibilità macOS · 12 ottobre 2026**

**Italiano** · [English](#english)

> **Versione consigliata:** questa Build 18 sostituisce la Build 17, che non si avviava su macOS 27.0.1 a causa di un requisito di sistema errato incorporato nell'eseguibile.

## Novità e correzioni

### Compatibilità macOS corretta
- Risolto il problema di compilazione che incorporava nel binario della **Build 17** un requisito minimo di **macOS 27.2**, nonostante `Info.plist` dichiarasse macOS 12.0.
- La Build 18 imposta esplicitamente il target **Apple Silicon (`arm64`), macOS 12.0** e verifica il valore reale `LC_BUILD_VERSION / minos` prima di firmare l'app e creare il DMG.
- Aggiunti controlli di sicurezza al packaging per impedire la distribuzione di un installer con requisiti macOS non coerenti.

### Funzionalità confermate
Restano invariate rispetto alla 0.5.1 Beta: integrazione con gli indirizzi `halley://`, apertura e monitoraggio dei documenti RTF in Microsoft Word, invio al server dopo la chiusura del documento, recupero manuale, protezione delle copie locali e notifiche silenziose dopo conferma di ricezione **HTTP 200 + OK**. Nessuna modifica al protocollo Halley.

## Compatibilità e verifiche

- **Architettura:** Mac con processore Apple Silicon (`arm64`); non è disponibile una build Intel.
- **Requisito dichiarato:** macOS 12.0 o successivo.
- **Ambiente collaudato:** Mac mini Apple Silicon con **macOS 27.0.1**, usando la versione definitiva compilata da `main`. Verificati generazione DMG, checksum SHA-256, installazione dal DMG, avvio, finestra Informazioni (Build 18) e flusso di modifica/salvataggio/chiusura/invio con Microsoft Word e un ambiente Halley autorizzato.
- **Limite del collaudo:** il target `minos 12.0` non costituisce una verifica pratica di tutte le versioni macOS precedenti a 27.0.1. È richiesto Microsoft Word per macOS.

## Download e installazione

- **Installer:** [HalleyMac-0.5.1-beta-build18-arm64.dmg](https://github.com/tiertoast/HalleyMac/releases/download/v0.5.1-beta.1/HalleyMac-0.5.1-beta-build18-arm64.dmg)
- **Verifica integrità:** [DMG_SHA256SUMS.txt](https://github.com/tiertoast/HalleyMac/releases/download/v0.5.1-beta.1/DMG_SHA256SUMS.txt)

```bash
shasum -a 256 -c DMG_SHA256SUMS.txt
```

**SHA-256 del DMG:** `6cfc016db76de293b4a64279a8f74658ace7978f72381869083722e31840d7be`

Chiudere HalleyMac se già aperto, montare il DMG e trascinare l'app nella cartella **Applicazioni**, sostituendo l'eventuale versione precedente. HalleyMac funziona dalla **barra dei menu**, con l'icona a forma di cometa; non compare normalmente nel Dock.

**Firma e sicurezza:** applicazione firmata *ad-hoc* e **non notarizzata** da Apple. macOS potrebbe richiedere un'autorizzazione esplicita in **Impostazioni di Sistema → Privacy e sicurezza**. Non disabilitare globalmente Gatekeeper. Autorizzare l'automazione di Microsoft Word solo se richiesta da macOS.

## Licenza e attribuzione

**[PolyForm Noncommercial License 1.0.0](https://polyformproject.org/licenses/noncommercial/1.0.0/)** — progetto *source-available*, non software open source OSI. L'uso commerciale non è automaticamente autorizzato. `LICENSE` e `NOTICE` sono inclusi nell'app.

**Required Notice: Copyright (c) 2026 Andrea Oregioni.**

**Progetto indipendente e non ufficiale:** HalleyMac non è affiliato, approvato o supportato da Halley. Utilizzare soltanto ambienti e documenti autorizzati; non pubblicare documenti amministrativi, credenziali o URL Halley attivi.

---

## English

**macOS compatibility maintenance release · October 12, 2026**

> **Recommended build:** Build 18 replaces Build 17, whose executable incorrectly required macOS 27.2 and therefore failed to launch on macOS 27.0.1.

### Fixes

- Explicit **`arm64-apple-macosx12.0` deployment target** for the distributed app, fixing Build 17's accidental macOS 27.2 minimum.
- Build-time and DMG packaging checks now validate the executable's actual Mach-O `LC_BUILD_VERSION / minos` against `Info.plist`.
- **No changes** to the Halley protocol, Word document workflow, local document safeguards, preferences, or silent upload-acknowledgment notifications.

### Compatibility and validation

- **Apple Silicon (`arm64`)** only; macOS **12.0 or later** declared, with Microsoft Word for macOS required.
- Validated on an **Apple Silicon Mac mini running macOS 27.0.1**: clean build from `main`, DMG generation and SHA-256 check, DMG-based installation, launch, About (Build 18), and an authorized Word/Halley edit-save-close-upload round trip.
- The declared macOS 12.0 deployment target **does not imply runtime testing on every macOS version**; releases older than 27.0.1 have not been independently validated.

### Download and installation

- [Build 18 Apple Silicon DMG](https://github.com/tiertoast/HalleyMac/releases/download/v0.5.1-beta.1/HalleyMac-0.5.1-beta-build18-arm64.dmg)
- [SHA-256 checksum file](https://github.com/tiertoast/HalleyMac/releases/download/v0.5.1-beta.1/DMG_SHA256SUMS.txt)

**DMG SHA-256:** `6cfc016db76de293b4a64279a8f74658ace7978f72381869083722e31840d7be`

Quit any running HalleyMac instance, open the DMG, and drag HalleyMac to **Applications**, replacing the previous copy. It runs in the **menu bar**, not normally in the Dock.

**Security:** ad-hoc signed, **not Apple notarized**. On first launch, macOS may require explicit approval under **System Settings → Privacy & Security**. Do not disable Gatekeeper globally. Allow Word automation when requested.

### License and attribution

**[PolyForm Noncommercial License 1.0.0](https://polyformproject.org/licenses/noncommercial/1.0.0/)** — *source-available*, not OSI open source. Commercial exploitation requires separate authorization. `LICENSE` and `NOTICE` are embedded in the app bundle.

**Required Notice: Copyright (c) 2026 Andrea Oregioni.**

Independent, unofficial project. Not affiliated with, endorsed by, or supported by Halley. Use authorized environments and documents only.
