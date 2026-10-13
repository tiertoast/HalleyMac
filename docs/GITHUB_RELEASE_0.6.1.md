# HalleyMac 0.6.1 Beta · Build 21

**13 ottobre 2026** · Apple Silicon (`arm64`) · macOS 12.0 o successivo*

> **Invii più affidabili, documenti più facili da controllare e recuperare.** La 0.6.1 perfeziona l'esperienza della 0.6.0, mantenendo la gestione di **tre documenti Halley simultanei**.

### Scarica e installa

| File | Download |
| --- | --- |
| Installer Apple Silicon · Build 21 | [HalleyMac-0.6.1-beta-build21-arm64.dmg](https://github.com/tiertoast/HalleyMac/releases/download/v0.6.1-beta/HalleyMac-0.6.1-beta-build21-arm64.dmg) |
| Verifica integrità | [DMG_SHA256SUMS.txt](https://github.com/tiertoast/HalleyMac/releases/download/v0.6.1-beta/DMG_SHA256SUMS.txt) |

Scarica **entrambi** i file nella stessa cartella, poi verifica il DMG:

```bash
shasum -a 256 -c DMG_SHA256SUMS.txt
```

**SHA-256 del DMG registrato da GitHub:** `8bed2b00f15530a21a2c4d76e3d716ddb29943bf52ab58f9e50fb633ee3d5682`

Completa e chiudi le operazioni Halley in corso, esci dalla versione precedente e trascina **HalleyMac.app** dal DMG in **Applicazioni**. Non cancellare le copie RTF protette durante l'aggiornamento.

### Novità della 0.6.1

- **Invii più sicuri.** HalleyMac registra la ricezione soltanto dopo HTTPS verso il server previsto, con risposta **HTTP 200 + OK** e senza errori di rete. Timeout, connessioni interrotte, risposte inattese e ACK invalidi restano **da verificare**.
- **Nessun reinvio inconsapevole.** Le operazioni già marcate `attempted` nel **Portachiavi macOS** non possono essere ripetute automaticamente. Un esito incerto non significa necessariamente che il server non abbia ricevuto il documento.
- **Stato dei documenti più chiaro.** Nel menu, «In modifica», «Da verificare» e «Invio in corso» hanno **contatori distinti**, anche con più file aperti.
- **Copie locali recuperabili.** Le copie RTF non confermate riportano data e ora; gli avvisi si possono **archiviare e ripristinare**, senza cancellare file o creare una falsa conferma di ricezione.
- **Menu sempre aggiornato.** Dopo «Elimina tutto…» le voci obsolete scompaiono; puoi **mostrare o nascondere «Copie archiviate»** dalle Impostazioni senza modificare i documenti.
- **Promemoria delle 23:50.** Notifica silenziosa **solo se almeno un documento Word è ancora in modifica e non inviato**. Al massimo una volta al giorno, disattivabile; **nessun invio automatico a mezzanotte**.
- **Impostazioni riorganizzate.** Sezioni Aspetto, Notifiche e Documenti temporanei, testi leggibili in modalità Chiara/Scura e comandi di pulizia allineati.

### Collaudi effettuati

Verificati dall'autore su Mac Apple Silicon: suite offline, compilazione, flusso normale **Word → Halley**, disconnessione **prima** della chiusura di Word con copia locale conservata, stati simultanei dei documenti, interfaccia Chiaro/Scuro, pulsanti e gestione delle copie archiviate.

### Limiti di questa Beta

- Restano da collaudare separatamente **una connessione interrotta durante una POST già in transito** e un **Portachiavi effettivamente negato o bloccato**. Il test con rete assente prima della chiusura di Word non copre il primo scenario.
- Identificativi Halley scaduti, due enti con host distinti e notifica effettivamente consegnata alle 23:50 richiedono ancora prove specifiche.
- In caso di invio incerto **verifica prima il portale Halley**: non ripetere una trasmissione che potrebbe essere già stata ricevuta.
- *macOS 12.0 è il **target minimo dichiarato**, non una garanzia di collaudo su tutte le versioni successive.* App **firmata ad hoc e non notarizzata**. Progetto indipendente, non affiliato né ufficialmente supportato da Halley.

**Versione precedente:** [HalleyMac 0.6.0 Beta · Build 20](https://github.com/tiertoast/HalleyMac/releases/tag/v0.6.0-beta)  
**Documentazione completa:** [Note di rilascio IT/EN](https://github.com/tiertoast/HalleyMac/blob/main/docs/RELEASE_0.6.1.md)

---

## English — Release summary

**HalleyMac 0.6.1 Beta · Build 21** improves upload reliability and the native macOS experience. Uploads are acknowledged **only** after a valid HTTP **200 + OK** response from the expected HTTPS endpoint. Uncertain results are protected, **never automatically retried**, and require checking Halley before starting a new operation.

New features include **separate editing/review counters**, dated protected RTF copies, **reversible archive/restore notices** (not server receipts), automatic menu refresh after file deletion, an opt-out toggle for archived copies, and a **silent 23:50 reminder only when an unsent Word document is still being edited**. Preferences have been reorganized and verified in Light and Dark modes.

**Author-tested:** offline suites, macOS build, normal Word-to-Halley submission, network disconnected *before* Word closes, simultaneous menu states, and archived-copy controls. **Further Beta QA:** actual mid-POST network interruption, denied/locked Keychain, expired Halley operations, two different tenant hosts, delivery of the real 23:50 notification and broader macOS compatibility.

**Platform:** Apple Silicon (`arm64`), declared minimum macOS 12.0. Ad-hoc signed, **not notarized**. [Download DMG](https://github.com/tiertoast/HalleyMac/releases/download/v0.6.1-beta/HalleyMac-0.6.1-beta-build21-arm64.dmg) · [SHA-256 checksum](https://github.com/tiertoast/HalleyMac/releases/download/v0.6.1-beta/DMG_SHA256SUMS.txt).

**License:** PolyForm Noncommercial 1.0.0. Unofficial, independent project.

**Required Notice: Copyright (c) 2026 Andrea Oregioni.**
