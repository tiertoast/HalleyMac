# Pubblicazione pubblica e Release 0.5.1 — Checklist

**Italiano** · [English](PUBLICATION_CHECKLIST.en.md)

**Versione attuale: [0.5.1 Beta · Build 18](https://github.com/tiertoast/HalleyMac/releases/tag/v0.5.1-beta.1)**, disponibile con DMG e checksum. La Build 17 resta documentata come precedente versione con un requisito macOS errato. Non sono state avviate GitHub Actions.

## Build 18 correttiva — pubblicazione del 12 ottobre 2026

- [x] [PR #15](https://github.com/tiertoast/HalleyMac/pull/15) integrata in `main`, commit `46777b2fe3ba9c2d8d8ac593dff35b6ad5d8c998`: deployment target arm64 macOS 12.0 esplicito e controlli Mach-O negli script di build e packaging.
- [x] `CFBundleVersion` aggiornato a **18**, versione applicativa invariata a **0.5.1**.
- [x] Compilazione, firma ad-hoc, installazione da DMG e flusso Word/Halley verificati su Mac mini Apple Silicon con **macOS 27.0.1**; requisito binario `minos 12.0`.
- [x] [Pre-release v0.5.1-beta.1](https://github.com/tiertoast/HalleyMac/releases/tag/v0.5.1-beta.1) pubblicata con DMG Build 18 e checksum. Digest GitHub DMG: `6cfc016db76de293b4a64279a8f74658ace7978f72381869083722e31840d7be`.
- [x] [Note di rilascio bilingue della Build 18](RELEASE_0.5.1_BUILD18.md) preparate per il corpo della Release GitHub.
- [ ] Sostituire il testo breve della Release GitHub con le note formattate; ritirare le Release 0.5.0 e Build 17 preservandone i tag, secondo la decisione dell'autore.

## Prima di cambiare visibilità

- [x] Testo ufficiale [PolyForm Noncommercial 1.0.0](../LICENSE), non modificato.
- [x] Avviso di copyright [NOTICE](../NOTICE): `Required Notice: Copyright (c) 2026 Andrea Oregioni.`.
- [x] README, SECURITY, changelog, roadmap, politiche contributi e documentazione aggiornati in italiano e inglese.
- [x] L'autore ha dichiarato lo sviluppo **personale e autonomo, non commissionato**; verificati i file correnti (sorgenti, documentazione, risorse originali, nessun documento amministrativo tracciato). Resta sua responsabilità verificare eventuali diritti di terzi prima della pubblicazione.
- [x] **Revisione manuale dei file storici, branch e tag**: esito positivo comunicato dall'autore l'11 ottobre 2026. Gitleaks ha inoltre segnalato «no leaks found». Un audit manuale/automatico riduce il rischio ma non garantisce l'assenza assoluta di dati riservati.
- [x] Scansione locale dell'intera cronologia con [Gitleaks](https://github.com/gitleaks/gitleaks) (`gitleaks git --log-opts="--all" --redact .`): **«no leaks found»**, esito comunicato dall'autore l'11 ottobre 2026. **Rimane necessario il controllo manuale dei nomi e dei contenuti storici**: gli scanner automatici non rilevano necessariamente ogni dato riservato. Non pubblicare credenziali o segnalazioni contenenti segreti.
- [ ] Controllare la sezione **Settings → Actions → General**: lasciare i workflow con trigger `workflow_dispatch` e decidere consapevolmente le autorizzazioni ai workflow e alle Pull Request di fork.

## Preparazione della Build 17 definitiva

- [x] [PR #10](https://github.com/tiertoast/HalleyMac/pull/10) integrata in `main`. Prima del tag, aggiornare comunque il clone locale con `git switch main && git pull --ff-only origin main`.
- [x] Test offline, controllo script, compilazione e regressione Word/Halley eseguiti e confermati dall'autore. Nessuna GitHub Action utilizzata.
- [x] Ricompilazione locale con `bash ./build.sh` eseguita e confermata sul ramo di licenza prima del merge; `LICENSE` e `NOTICE` inclusi nel bundle.
- [x] DMG rigenerato e verificato localmente con `bash ./scripts/build_dmg.sh artifacts` sul codice testato e poi integrato in `main`.
- [x] Firma ad-hoc, installazione, icona standard del volume, Finder, notifiche ON/OFF e flusso Word/Halley collaudati dall'autore.
- [x] Finestra **Informazioni su HalleyMac** con © 2026 Andrea Oregioni, licenza PolyForm e pulsante «Licenza», temi Chiaro/Scuro: verifica positiva comunicata dall'autore.

## Visibilità e protezioni GitHub

- [x] **Visibilità repository:** Public (verificata su GitHub l'11 ottobre 2026).
- [x] Ruleset **`Protect main`** attivo: PR obbligatorie, force push e cancellazione bloccati, 0 approvazioni richieste e nessuno status check obbligatorio.
- [ ] Verificare le funzionalità di sicurezza disponibili e, se possibile, abilitare secret scanning, push protection e **Private Vulnerability Reporting**.
- [ ] Verificare da una sessione non autenticata il README pubblico, [LICENSE](../LICENSE), [NOTICE](../NOTICE) e l'avviso di indipendenza da Halley.

## Tag e Release

- [x] Tag annotato **`v0.5.1-beta`** verificato sul commit finale Build 17 `fd179c6af726856e45259f1b73d39eb93078e535`.
- [x] [Pre-release GitHub 0.5.1 Beta — Build 17](https://github.com/tiertoast/HalleyMac/releases/tag/v0.5.1-beta) pubblicata con le [note di rilascio](RELEASE_0.5.1.md).
- [x] **HalleyMac-0.5.1-beta-arm64.dmg** e **DMG_SHA256SUMS.txt** allegati alla pre-release; nessun documento amministrativo allegato.
- [x] GitHub mostra entrambi gli allegati e il digest SHA-256 (`eb8df01931e99fe65dc38889d7a2f88c7dc5334ad92623f138329793fcfa4258`); checksum locale confermato dall'autore. Required Notice e link alla licenza verificati nelle note. Non ripetuto un download indipendente.
- [ ] Mantenere invariato il tag storico `v0.5.0-beta`. Per la Release precedente, se necessario, aggiornare soltanto le **note della Release** per rimandare alle condizioni di licenza attuali senza modificare il vecchio tag.

> Una repository pubblica con licenza **noncommercial** è *source-available* e non open source secondo la definizione OSI. Il fork visibile su GitHub non è equivalente all'autorizzazione allo sfruttamento commerciale.
