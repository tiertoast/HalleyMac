# Pubblicazione pubblica e Release HalleyMac — Checklist

**Italiano** · [English](PUBLICATION_CHECKLIST.en.md)

> **Nota:** i numeri di issue e PR citati prima del 16 dicembre 2026 si riferiscono al repository originale, non pubblico; qui restano come riferimento storico. Gli hash dei commit sono quelli della storia attuale.

**Versione attuale: [0.5.2 Beta · Build 19](https://github.com/tiertoast/HalleyMac/releases/tag/v0.5.2-beta)**, disponibile con DMG e checksum SHA-256. La 0.5.1 Beta Build 18 resta disponibile come versione precedente. Non sono state avviate GitHub Actions.

## 0.5.2 Beta — Build 19 (12 ottobre 2026)

- [x] PR #17 integrata: accessibilità VoiceOver, navigazione da tastiera e miglioramenti di contrasto. Cinque controlli manuali confermati dall'autore.
- [x] PR #18 integrata: `CFBundleShortVersionString=0.5.2`, `CFBundleVersion=19`, DMG dedicato, requisito arm64/macOS `minos 12.0` verificato dallo script.
- [x] Compilazione e installazione definitiva da DMG, accessibilità e flusso Word/Halley collaudati dall'autore sul Mac mini Apple Silicon con macOS 27.0.1.
- [x] [Release v0.5.2-beta](https://github.com/tiertoast/HalleyMac/releases/tag/v0.5.2-beta) pubblicata con [note bilingui](RELEASE_0.5.2.md), `HalleyMac-0.5.2-beta-build19-arm64.dmg` e `DMG_SHA256SUMS.txt`.
- [x] Digest SHA-256 del DMG verificato nei metadati GitHub: `4b1d5a3237ef2351e1ed13f167311471be1305192952dfa996eea556f491b19b`. Integrità della copia locale confermata dall'autore; nessun download indipendente ripetuto.
- [ ] Verifica pratica di ulteriori versioni macOS/Word/browser rinviata alla 0.6.0; il target dichiarato 12.0 non garantisce collaudi su tutte le release precedenti.

## Build 18 correttiva — pubblicazione del 12 ottobre 2026

- [x] PR #15 integrata in `main`, commit `bd2bb63b1c0f88baea19e45dafd4288aa0d33403`: deployment target arm64 macOS 12.0 esplicito e controlli Mach-O negli script di build e packaging.
- [x] `CFBundleVersion` aggiornato a **18**, versione applicativa invariata a **0.5.1**.
- [x] Compilazione, firma ad-hoc, installazione da DMG e flusso Word/Halley verificati su Mac mini Apple Silicon con **macOS 27.0.1**; requisito binario `minos 12.0`.
- [x] [Pre-release v0.5.1-beta.1](https://github.com/tiertoast/HalleyMac/releases/tag/v0.5.1-beta.1) pubblicata con DMG Build 18 e checksum. Digest GitHub DMG: `6cfc016db76de293b4a64279a8f74658ace7978f72381869083722e31840d7be`.
- [x] [Note di rilascio bilingue della Build 18](RELEASE_0.5.1_BUILD18.md) preparate per il corpo della Release GitHub.
- [x] La Release Build 18 usa le note bilingui complete; le Release precedenti 0.5.0 e Build 17 sono state ritirate preservando i tag storici.

## Prima di cambiare visibilità

- [x] Testo ufficiale [PolyForm Noncommercial 1.0.0](../LICENSE), non modificato.
- [x] Avviso di copyright [NOTICE](../NOTICE): `Required Notice: Copyright (c) 2026 Andrea Oregioni.`.
- [x] README, SECURITY, changelog, roadmap, politiche contributi e documentazione aggiornati in italiano e inglese.
- [x] L'autore ha dichiarato lo sviluppo **personale e autonomo, non commissionato**; verificati i file correnti (sorgenti, documentazione, risorse originali, nessun documento amministrativo tracciato). Resta sua responsabilità verificare eventuali diritti di terzi prima della pubblicazione.
- [x] **Revisione manuale dei file storici, branch e tag**: esito positivo comunicato dall'autore l'11 ottobre 2026. Gitleaks ha inoltre segnalato «no leaks found». Un audit manuale/automatico riduce il rischio ma non garantisce l'assenza assoluta di dati riservati.
- [x] Scansione locale dell'intera cronologia con [Gitleaks](https://github.com/gitleaks/gitleaks) (`gitleaks git --log-opts="--all" --redact .`): **«no leaks found»**, esito comunicato dall'autore l'11 ottobre 2026. **Rimane necessario il controllo manuale dei nomi e dei contenuti storici**: gli scanner automatici non rilevano necessariamente ogni dato riservato. Non pubblicare credenziali o segnalazioni contenenti segreti.
- [ ] Controllare la sezione **Settings → Actions → General**: lasciare i workflow con trigger `workflow_dispatch` e decidere consapevolmente le autorizzazioni ai workflow e alle Pull Request di fork.

## Preparazione della Build 17 definitiva

- [x] PR #10 integrata in `main`. Prima del tag, aggiornare comunque il clone locale con `git switch main && git pull --ff-only origin main`.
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

- [x] Tag annotato **`v0.5.1-beta`** verificato sul commit finale Build 17 `02f0bc3b9623f25989baa8963c922fb9e4e89a5a`.
- [x] [Pre-release GitHub 0.5.1 Beta — Build 17](https://github.com/tiertoast/HalleyMac/releases/tag/v0.5.1-beta) pubblicata con le [note di rilascio](RELEASE_0.5.1.md).
- [x] **HalleyMac-0.5.1-beta-arm64.dmg** e **DMG_SHA256SUMS.txt** allegati alla pre-release; nessun documento amministrativo allegato.
- [x] GitHub mostra entrambi gli allegati e il digest SHA-256 (`eb8df01931e99fe65dc38889d7a2f88c7dc5334ad92623f138329793fcfa4258`); checksum locale confermato dall'autore. Required Notice e link alla licenza verificati nelle note. Non ripetuto un download indipendente.
- [ ] Mantenere invariato il tag storico `v0.5.0-beta`. Per la Release precedente, se necessario, aggiornare soltanto le **note della Release** per rimandare alle condizioni di licenza attuali senza modificare il vecchio tag.

> Una repository pubblica con licenza **noncommercial** è *source-available* e non open source secondo la definizione OSI. Il fork visibile su GitHub non è equivalente all'autorizzazione allo sfruttamento commerciale.
