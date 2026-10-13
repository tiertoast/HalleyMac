# HalleyMac 0.6.0 Beta — Build 20

**13 ottobre 2026 · [GitHub pre-release pubblicata](https://github.com/tiertoast/HalleyMac/releases/tag/v0.6.0-beta)**

**Italiano** · [English](#english)

> **Novità principale:** fino a **tre documenti Halley aperti e modificati contemporaneamente** in Microsoft Word, con trasferimenti indipendenti e recupero sicuro dell'operazione originale dopo un riavvio di HalleyMac.

## Cosa cambia

- **Tre documenti simultanei:** ogni richiesta `halley://` ha un UUID, un RTF locale e un monitor Word indipendenti. Sono supportati salvataggi e chiusure in ordine variabile; la quarta richiesta è rifiutata senza alterare le sessioni esistenti.
- **Monitor Word più robusto:** lettura serializzata dei documenti, conferma OPEN → CLOSED e due letture RTF stabili prima dell'invio automatico. Gli errori transitori AppleScript `-1700`/`-1712` vengono ritentati in modo limitato, **senza presumere mai una chiusura riuscita**.
- **Recupero per documento:** menu dedicato con «Mostra copia locale», «Invia documento salvato a Halley…» e gestione degli stati che richiedono verifica. La chiusura forzata di Word non deve cancellare le copie locali.
- **Riavvio di HalleyMac:** le copie locali pendenti o incerte rimangono accessibili. Per le **nuove** operazioni della 0.6.0, l'identità minima dell'operazione (`host`, `nrec`) è conservata nel **Portachiavi macOS**; quando nessuna POST documento è mai stata tentata, il menu propone **«Invio manuale»** verso l'operazione originale.
- **Protezione contro invii duplicati:** prima di trasmettere il documento, il tentativo viene registrato persistentemente come `attempted`. Dopo un crash, timeout o esito incerto, HalleyMac non ripete automaticamente l'upload. L'invio recuperato è esplicito, richiede conferma dell'utente e due controlli della chiusura in Word.
- **Notifica silenziosa:** anche il recupero manuale con HTTP `200` e risposta `OK` usa soltanto la notifica macOS già prevista (se abilitata); nessun popup diagnostico di successo. Gli avvisi di errore restano.

## Test e compatibilità

**Prove riferite come superate dall'autore sul Mac mini Apple Silicon (13 ottobre 2026):**

- Tre documenti in parallelo, modifica/salvataggio e chiusura anche rapida, simultanea o fuori ordine, con altri file Word aperti.
- Rifiuto della quarta richiesta; doppia modifica dello stesso atto bloccata dal portale web.
- Correzione del problema AppleScript `-1700` non più riprodotto nei successivi stress test.
- Chiusura forzata di Word con due sessioni: copie recuperabili e invii manuali corretti.
- Standby e ripresa del Mac con due documenti ancora aperti.
- Uscita e riavvio di HalleyMac: individuazione delle copie e completamento manuale dell'**operazione originale** in Halley, con successiva verifica della notifica silenziosa.
- **Verifica del rilascio completata:** l'autore ha confermato installazione del **DMG Build 20** e funzionamento dei dialoghi finali. Asset, digest SHA-256 e tag annotato sono stati verificati su GitHub. Restano test dedicati alle condizioni di guasto più rare.

**Limiti noti e precauzioni:**

- La gestione simultanea è limitata a **tre** operazioni. Il comportamento di due tenant contemporanei non è stato verificato end-to-end.
- **Le copie create con versioni precedenti** non contengono le nuove informazioni protette nel Portachiavi: restano disponibili come RTF locali, ma **non** possono usare il comando per riprendere la stessa operazione Halley.
- **Una POST con esito incerto non viene ripetuta automaticamente.** Controllare il documento sul portale prima di aprire una nuova operazione; un HTTP `200 + OK` conferma la ricezione, non tutte le eventuali elaborazioni successive del gestionale.
- Test dedicati su perdita rete durante l'upload, Portachiavi non disponibile, identificativo remoto scaduto e permesso Automazione negato sono ancora da completare. Usare solo ambienti e documenti autorizzati.
- **Architettura:** solo Apple Silicon (`arm64`). **Target binario:** macOS **12.0**; non significa compatibilità verificata con tutte le versioni macOS 12+. App firmata *ad hoc*, **non notarizzata**.

## Download e installazione

La [pre-release `v0.6.0-beta`](https://github.com/tiertoast/HalleyMac/releases/tag/v0.6.0-beta) include:
- [HalleyMac-0.6.0-beta-build20-arm64.dmg](https://github.com/tiertoast/HalleyMac/releases/download/v0.6.0-beta/HalleyMac-0.6.0-beta-build20-arm64.dmg)
- [DMG_SHA256SUMS.txt](https://github.com/tiertoast/HalleyMac/releases/download/v0.6.0-beta/DMG_SHA256SUMS.txt) (digest SHA-256 del DMG)

Scaricare entrambi i file dalla stessa Release, poi verificare:

```bash
shasum -a 256 -c DMG_SHA256SUMS.txt
```

Chiudere tutte le operazioni Halley in corso, uscire dall'app precedente, montare il DMG e trascinare **HalleyMac.app** in **Applicazioni**. Non sostituire l'app durante un upload pendente. L'app appare nella barra dei menu. Eventuali richieste di Automazione Microsoft Word o accesso al Portachiavi devono riferirsi all'app installata.

**Versione precedente:** [0.5.2 Beta Build 19](https://github.com/tiertoast/HalleyMac/releases/tag/v0.5.2-beta). Le copie protette dei documenti non vengono eliminate dalla semplice sostituzione dell'app.

## Sicurezza e licenza

Progetto indipendente, non affiliato o supportato da Halley. Nessuna password o contenuto RTF è inserito nei dati dell'operazione sul Portachiavi; i log non includono `host`, `nrec` o nomi degli atti.

Sorgenti *source-available* secondo **PolyForm Noncommercial 1.0.0**; `LICENSE` e `NOTICE` sono inclusi nell'app.

**Required Notice: Copyright (c) 2026 Andrea Oregioni.**

---

# English

## HalleyMac 0.6.0 Beta — Build 20 (published pre-release)

**October 13, 2026 · [Published on GitHub](https://github.com/tiertoast/HalleyMac/releases/tag/v0.6.0-beta).**

**What's new:** up to **three concurrently edited Halley RTF documents**, each with its own Word close monitor and upload operation. The fourth request is rejected. Word monitoring was hardened against transient AppleScript errors `-1700`/`-1712` without treating errors as confirmed document closure.

**Safe recovery:** local copies remain protected after Word quits unexpectedly or HalleyMac restarts. For **new 0.6.0 sessions**, the original Halley host and operation ID are stored in macOS Keychain, keyed by the local UUID. If **no document POST has been attempted**, the user may explicitly complete the original waiting Halley operation with the **“Invio manuale”** action, after confirming the document is saved and closed in Word.

An irreversible `attempted` marker is persisted **before** any document POST; uncertain or interrupted uploads are never repeated automatically. After HTTP `200` and `OK`, the manual-recovery path uses the same **silent native confirmation notification** as other uploads, with error alerts retained.

**User-reported QA (Apple Silicon Mac mini):** multiple simultaneous documents, out-of-order and near-simultaneous closes, unrelated Word files, capacity rejection, force-quitting Word and recovering two documents, Mac sleep/wake, finding local copies after restarting HalleyMac, and manually completing the original waiting browser operations. The silent-notification refinement was subsequently reported working. Final DMG installation and checksum verification are **still required**.

**Known limits:** no verified end-to-end concurrent two-tenant test; network loss during POST, denied Keychain/Automation permissions and expired operations still require targeted testing. Pre-0.6.0 local copies have no Keychain operation record and can only be recovered as files. A server `200 + OK` is not by itself proof of all downstream portal processing. Only authorized dummy documents should be used for experiments.

**Platform:** Apple Silicon `arm64` only, binary deployment target macOS 12.0 (not every macOS 12+ release tested). Ad-hoc signed and **not Apple notarized**.

**Published installer:** download [HalleyMac-0.6.0-beta-build20-arm64.dmg](https://github.com/tiertoast/HalleyMac/releases/download/v0.6.0-beta/HalleyMac-0.6.0-beta-build20-arm64.dmg) and [DMG_SHA256SUMS.txt](https://github.com/tiertoast/HalleyMac/releases/download/v0.6.0-beta/DMG_SHA256SUMS.txt) from the same [GitHub pre-release](https://github.com/tiertoast/HalleyMac/releases/tag/v0.6.0-beta). Verify with `shasum -a 256 -c DMG_SHA256SUMS.txt`, quit the previous app with all Halley operations finished, then drag the new app to Applications.

**Previous version:** [0.5.2 Beta Build 19](https://github.com/tiertoast/HalleyMac/releases/tag/v0.5.2-beta).

Independent, unofficial project; **PolyForm Noncommercial 1.0.0**.

**Required Notice: Copyright (c) 2026 Andrea Oregioni.**
