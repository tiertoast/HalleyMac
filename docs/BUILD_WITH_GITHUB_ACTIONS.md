# Compilare HalleyMac con GitHub Actions

Per testare l'app su un altro Mac non serve installare Xcode sulla macchina di destinazione.

1. Apri **Actions → Build HalleyMac macOS** nel repository privato.
2. Scegli **Run workflow**, lascia come branch **main** e imposta `version` su `v0.4.5-beta`.
3. Avvia la build e attendi il risultato verde.
4. Apri la run completata e, nella sezione **Artifacts**, scarica `HalleyMac-v0.4.5-beta-macOS-arm64`.
5. Estrai prima l'archivio di GitHub, poi `HalleyMac-v0.4.5-beta-macOS-arm64.zip`.
6. Chiudi eventuali copie di HalleyMac. Copia `HalleyMac.app` nella cartella `/Applications` del Mac di destinazione.
7. Avvia l'applicazione dalla cartella Applicazioni e consenti l'automazione di Microsoft Word se richiesto.

La build usa un runner macOS Apple Silicon ed e' firmata in modalita' ad-hoc, **non** notarizzata da Apple. Gatekeeper puo' richiedere autorizzazione specifica in Impostazioni → Privacy e sicurezza; non disattivare le protezioni globali.

Il codice compilato e' quello del tag scelto, mentre il workflow risiede su `main`. Conserva un tag per ogni versione stabile verificata.

Non caricare documenti, credenziali o archivi di traffico sul repository. Il workflow pubblica come artifact soltanto l'app compilata e il suo checksum SHA-256. Gli artifacts scadono dopo 30 giorni.

Nota: la build su GitHub non testa automaticamente l'interazione reale con Word e Halley. Esegui i test manuali indicati in `docs/TESTPLAN.md` prima di considerare affidabile un aggiornamento.
