# HalleyMac 0.6.1 Beta · Build 21

**Apple Silicon · macOS 12.0+ (target dichiarato) · Pre-release**

> **Invii più sicuri, stato dei documenti più chiaro e copie sempre recuperabili.**

### Novità

- **Trasferimenti fail-closed.** Ricezione confermata soltanto con HTTPS verso l'endpoint previsto, HTTP **200 + OK** e nessun errore di rete. Timeout, disconnessioni, risposte inattese e ACK invalidi restano **incerti**, senza ritrasmissione automatica.
- **Protezione contro i duplicati.** Ogni upload richiede un'operazione Portachiavi ancora `prepared` per l'host e l'identificativo Halley previsti. Un tentativo già registrato non viene ripetuto.
- **Menu più chiaro.** Stati separati per **In modifica / Da verificare / Invio in corso**, con contatori indipendenti per ciascun documento.
- **Copie locali protette.** Data/ora delle copie da verificare, archivio degli avvisi **reversibile**, pulsanti per mostrare i file e ripristinare una segnalazione. Archiviare un avviso **non** equivale a ricezione confermata.
- **Pulizia coerente.** «Elimina tutto…» aggiorna il menu subito dopo lo spostamento nel Cestino. Una casella delle Impostazioni permette di nascondere o mostrare la sezione «Copie archiviate» **senza eliminare nulla**.
- **Avviso delle 23:50.** Notifica silenziosa **solo** se Word ha un documento Halley ancora in modifica e da inviare. Nessun upload automatico a mezzanotte; funzione disattivabile.
- **Impostazioni rifinite.** Aspetto, Notifiche e Documenti temporanei separati, testo leggibile in Chiaro/Scuro e pulsante distruttivo evidenziato.

### Verifiche e limiti Beta

**Collaudato dall'autore:** test offline, build macOS, invio normale, disconnessione prima di chiudere Word con copia protetta, menu multi-documento, grafica e archiviazione delle copie.

**Non ancora verificato con prove dedicate:** perdita di rete durante una POST già in transito, Portachiavi negato, operazioni Halley scadute, due enti distinti contemporaneamente e tutti i macOS supportati. Un invio con esito incerto **non** deve essere ritentato prima di aver controllato il gestionale.

### Download e installazione

Questa release contiene `HalleyMac-0.6.1-beta-build21-arm64.dmg` e `DMG_SHA256SUMS.txt`. Scarica entrambi nella stessa cartella e verifica:

```bash
shasum -a 256 -c DMG_SHA256SUMS.txt
```

Chiudi Word e HalleyMac **dopo aver completato tutte le operazioni**, poi trascina HalleyMac.app in Applicazioni. Target macOS 12.0, solo arm64; app firmata ad hoc e non notarizzata.

[Note dettagliate IT/EN](https://github.com/tiertoast/HalleyMac/blob/main/docs/RELEASE_0.6.1.md) · [Versione precedente 0.6.0 Beta](https://github.com/tiertoast/HalleyMac/releases/tag/v0.6.0-beta)

---

### English summary

**HalleyMac 0.6.1 Beta · Build 21** strengthens fail-closed upload acknowledgment and Keychain one-shot safeguards. It introduces separate menu counts for editing and review, reversible archive/restore notices for protected RTF copies, automatic menu refresh after file deletion, an optional Archived copies section, and a silent **23:50 reminder only for unsent Word edits**. Redesigned Preferences are clearer in Light and Dark modes.

Author-tested: offline suites, macOS build, normal Halley submission, disconnect-before-Word-close recovery and document/menu UI. **Still untested separately:** loss of network mid-POST, denied Keychain, expired remote sessions, different simultaneous tenant hosts and broad macOS compatibility.

Apple Silicon arm64, declared minimum macOS 12.0. Ad-hoc signed, not notarized. **PolyForm Noncommercial 1.0.0.** Unofficial independent project.

**Required Notice: Copyright (c) 2026 Andrea Oregioni.**
