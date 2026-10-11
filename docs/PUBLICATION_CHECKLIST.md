# Pubblicazione pubblica e Release 0.5.1 — Checklist

**Italiano** · [English](PUBLICATION_CHECKLIST.en.md)

Questa checklist prepara la visibilità pubblica di HalleyMac e la pubblicazione della **0.5.1 Beta · Build 17**. Non avvia né richiede GitHub Actions.

## Prima di cambiare visibilità

- [x] Testo ufficiale [PolyForm Noncommercial 1.0.0](../LICENSE), non modificato.
- [x] Avviso di copyright [NOTICE](../NOTICE): `Required Notice: Copyright (c) 2026 Andrea Oregioni.`.
- [x] README, SECURITY, changelog, roadmap, politiche contributi e documentazione aggiornati in italiano e inglese.
- [ ] Confermare personalmente di detenere i diritti sul codice e sulle risorse originali; escludere software proprietario di Halley, middleware, documenti e materiali di terzi non autorizzati.
- [ ] **Esaminare tutta la cronologia Git**, comprese branch, tag, file eliminati e commit precedenti, cercando segreti, URL reali, documenti o dati dell'ente. Una verifica del solo albero attuale non è sufficiente.
- [ ] Eseguire una scansione locale **dell'intera cronologia** con [Gitleaks](https://github.com/gitleaks/gitleaks). Un comando possibile (Homebrew installato): `brew install gitleaks`, poi dalla radice della repository `gitleaks git --log-opts="--all" --redact .`. Lo scanner non rileva necessariamente tutti i dati riservati: controllare anche manualmente l'elenco dei file presenti nei vecchi commit. Se emerge una credenziale, revocarla e correggere la cronologia **prima** di pubblicare. Non riversare mai segreti nei log o nelle Issues.
- [ ] Controllare la sezione **Settings → Actions → General**: lasciare i workflow con trigger `workflow_dispatch` e decidere consapevolmente le autorizzazioni ai workflow e alle Pull Request di fork.

## Preparazione della Build 17 definitiva

- [ ] Dopo il merge di questa documentazione in `main`, aggiornare il clone locale (`git switch main && git pull --ff-only origin main`).
- [ ] Eseguire `bash -n build.sh install.sh scripts/build_dmg.sh` e i test offline descritti in [TESTPLAN.md](TESTPLAN.md).
- [ ] **Ricompilare** con `bash ./build.sh` perché i nuovi `LICENSE` e `NOTICE` devono essere copiati in `HalleyMac.app/Contents/Resources`.
- [ ] Rigenerare il DMG con `bash ./scripts/build_dmg.sh artifacts`: controlla che LICENSE e NOTICE siano presenti nel bundle, oltre all'integrità del DMG.
- [ ] Verificare firma ad-hoc, installazione, icona standard del volume, finestra Finder, notifica silenziosa e flusso Word/Halley su documento fittizio autorizzato.
- [ ] Aprire **Informazioni su HalleyMac** e verificare che © 2026 Andrea Oregioni e **PolyForm Noncommercial 1.0.0** siano visibili, che il pulsante **Licenza** apra il testo ufficiale e che l'impaginazione rimanga corretta nei temi Chiaro/Scuro.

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
