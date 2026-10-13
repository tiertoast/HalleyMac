# HalleyMac 0.6.0 Beta · Build 20

**13 ottobre 2026** · Apple Silicon (`arm64`) · macOS 12.0 o successivo*

> **Tre documenti Halley contemporaneamente**, con monitoraggio Word indipendente e recupero manuale dell'operazione originale anche dopo un riavvio dell'app.

### Scarica e installa

| File | Download |
| --- | --- |
| Installer Apple Silicon | [HalleyMac-0.6.0-beta-build20-arm64.dmg](https://github.com/tiertoast/HalleyMac/releases/download/v0.6.0-beta/HalleyMac-0.6.0-beta-build20-arm64.dmg) |
| Verifica integrità | [DMG_SHA256SUMS.txt](https://github.com/tiertoast/HalleyMac/releases/download/v0.6.0-beta/DMG_SHA256SUMS.txt) |

Scarica entrambi i file nella stessa cartella e verifica il DMG prima di installare:

```bash
shasum -a 256 -c DMG_SHA256SUMS.txt
```

Chiudi tutte le operazioni Halley in corso, esci dalla versione precedente e trascina **HalleyMac.app** dal DMG in **Applicazioni**.

### Novità della 0.6.0

- **Fino a 3 modifiche simultanee.** Ogni documento ha il proprio RTF, monitor Word e invio; puoi salvarli e chiuderli in qualsiasi ordine. Una quarta richiesta viene rifiutata senza interrompere le precedenti.
- **Monitor Word più affidabile.** Controlli di chiusura indipendenti, invio dopo salvataggio stabile e gestione degli errori AppleScript temporanei `-1700` / `-1712`.
- **Recupero dopo chiusure impreviste.** Le copie locali restano protette quando Word o HalleyMac vengono chiusi.
- **Ripresa dell'operazione originale.** Per le nuove sessioni, HalleyMac conserva i dati minimi di collegamento nel **Portachiavi macOS**. Dopo il riavvio, puoi scegliere **«Invio manuale»** se non è già stato tentato un upload.
- **Niente duplicati automatici.** Un invio con esito incerto non viene ripetuto; una ricezione confermata produce soltanto la **notifica macOS silenziosa**.

### Test effettuati

Verificati dall'autore su Mac mini Apple Silicon: tre documenti contemporanei, salvataggi e chiusure fuori ordine, quarta richiesta rifiutata, chiusura forzata di Word, standby del Mac, recupero dopo riavvio di HalleyMac e restituzione dell'operazione originale al gestionale. Installazione da DMG e finestre di conferma testate.

### Limiti di questa Beta

- Il recupero dell'operazione originale **non è disponibile per copie create prima della 0.6.0**: restano però accessibili come RTF locali.
- In caso di **invio incerto**, verifica prima l'esito nel portale; HalleyMac non ritenta automaticamente.
- Restano da collaudare in modo dedicato: rete interrotta durante la POST, Portachiavi negato, identificativo Halley scaduto e due ambienti Halley simultanei.
- *macOS 12.0 è il requisito minimo del binario, **non** un collaudo completo su ogni versione supportata.* App firmata ad hoc, **non notarizzata**. Progetto non ufficiale e indipendente da Halley.

**Versione precedente:** [0.5.2 Beta · Build 19](https://github.com/tiertoast/HalleyMac/releases/tag/v0.5.2-beta)


### Dettagli di sicurezza

Il collegamento protetto associa un UUID locale a `host + nrec` nel **Portachiavi**. Il manifest RTF non conserva queste informazioni né il contenuto del documento nel Portachiavi. Lo stato `prepared → attempted` è persistito **prima** della POST. Un errore di rete o un ACK ambiguo lascia l'RTF protetto e richiede verifica manuale sul portale Halley.

Quando il trasferimento viene confermato con **HTTP 200 + OK**, HalleyMac registra la conferma locale. Questa conferma attesta la risposta del server, non eventuali fasi applicative successive del gestionale.

### Compatibilità e assistenza

| Voce | Stato |
| --- | --- |
| Architettura | Apple Silicon `arm64` |
| Requisito minimo del binario | macOS `12.0` |
| Microsoft Word | Necessario per la modifica RTF e il monitoraggio |
| Firma | Ad hoc; app non notarizzata |
| Numero massimo operazioni | 3 contemporanee |
| Firma digitale degli atti | Non inclusa in questa versione |

HalleyMac è un progetto indipendente, **non ufficiale**, non affiliato né supportato da Halley. Il codice è *source-available* secondo la licenza **PolyForm Noncommercial 1.0.0**. Non condividere log o documenti contenenti dati amministrativi; i report diagnostici dell'app utilizzano eventi minimali.

**Note di verifica:** la versione `v0.6.0-beta` punta al codice della Build 20 collaudata; l'installer DMG e il file SHA-256 sono allegati alla stessa pre-release. [Roadmap 0.6.x](ROADMAP.md) · [Piano dei test](TESTPLAN.md).

---

## English — Release summary

**HalleyMac 0.6.0 Beta · Build 20** adds **up to three concurrent Halley RTF edits** with independent Microsoft Word monitoring and uploads, improved transient AppleScript error handling, protected local documents and explicit recovery of the **original waiting Halley operation** after app restart.

New sessions store the minimal operation identity in macOS Keychain. **Manual upload** after restart is available only if no document POST has been attempted; uncertain submissions are never retried automatically. Confirmed uploads use silent native notifications.

**Author-tested on Apple Silicon Mac mini:** concurrent and out-of-order edits, capacity rejection, Word force-quit, Mac sleep/wake, app restart and original-operation recovery, installed DMG and final dialogs.

**Known Beta gaps:** network disruption mid-upload, denied Keychain access, expired remote operations and simultaneous cross-tenant testing. Older RTF copies are file-only recoveries. macOS deployment target: 12.0 (not every release tested). Ad-hoc signed and not notarized.

**Downloads:** [Build 20 DMG](https://github.com/tiertoast/HalleyMac/releases/download/v0.6.0-beta/HalleyMac-0.6.0-beta-build20-arm64.dmg) · [SHA-256 checksum file](https://github.com/tiertoast/HalleyMac/releases/download/v0.6.0-beta/DMG_SHA256SUMS.txt). Run `shasum -a 256 -c DMG_SHA256SUMS.txt` before installing.

**License:** PolyForm Noncommercial 1.0.0.

**Required Notice: Copyright (c) 2026 Andrea Oregioni.**
