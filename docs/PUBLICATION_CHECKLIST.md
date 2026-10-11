# Pubblicazione pubblica e Release 0.5.1 — Checklist

**Italiano** · [English](PUBLICATION_CHECKLIST.en.md)

Questa checklist prepara la visibilità pubblica di HalleyMac e la pubblicazione della **0.5.1 Beta · Build 17**. Non avvia né richiede GitHub Actions.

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

- [ ] **Settings → General → Danger Zone → Change repository visibility → Public**, solo dopo aver completato l'audit.
- [ ] In **Settings → Rules → Rulesets**, creare un ruleset per `main`: obbligo PR, blocco force push e cancellazione, nessuna approvazione obbligatoria se l'unico manutentore è lo stesso autore; evitare required checks non disponibili senza CI.
- [ ] Verificare le funzionalità di sicurezza disponibili e, se possibile, abilitare secret scanning, push protection e **Private Vulnerability Reporting**.
- [ ] Verificare da una sessione non autenticata il README pubblico, [LICENSE](../LICENSE), [NOTICE](../NOTICE) e l'avviso di indipendenza da Halley.

## Tag e Release

- [ ] Creare il tag annotato **`v0.5.1-beta`** su `main` **dopo** il merge della licenza e dei file NOTICE nel commit definitivo.
- [ ] Creare la GitHub Release **Pre-release**, titolo **HalleyMac 0.5.1 Beta — Build 17**, usando [la bozza delle note](RELEASE_0.5.1.md).
- [ ] Caricare il DMG **ricompilato dopo l'inclusione della licenza** e `DMG_SHA256SUMS.txt`. Non caricare documenti, configurazioni o log reali.
- [ ] Verificare download, hash SHA-256, accesso al sorgente, avviso `Required Notice` e URL ufficiale della licenza.
- [ ] Mantenere invariato il tag storico `v0.5.0-beta`. Per la Release precedente, se necessario, aggiornare soltanto le **note della Release** per rimandare alle condizioni di licenza attuali senza modificare il vecchio tag.

> Una repository pubblica con licenza **noncommercial** è *source-available* e non open source secondo la definizione OSI. Il fork visibile su GitHub non è equivalente all'autorizzazione allo sfruttamento commerciale.
