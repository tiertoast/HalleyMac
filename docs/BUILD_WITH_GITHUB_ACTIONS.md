# Compilare HalleyMac con GitHub Actions

**Italiano** · [English](BUILD_WITH_GITHUB_ACTIONS.en.md)

Per testare l'app su un altro Mac **non serve Xcode** sul computer di destinazione.

1. Aprire **Actions → Build HalleyMac macOS** nel repository privato.
2. Scegliere **Run workflow**, lasciare il branch **main** e impostare `version` su `v0.4.5-beta`.
3. Avviare la build e attendere il completamento con esito positivo.
4. Aprire l'esecuzione terminata e, nella sezione **Artifacts**, scaricare `HalleyMac-v0.4.5-beta-macOS-arm64`.
5. Estrarre l'archivio scaricato da GitHub, quindi `HalleyMac-v0.4.5-beta-macOS-arm64.zip`.
6. Chiudere eventuali copie di HalleyMac e copiare `HalleyMac.app` nella cartella `/Applications`.
7. Avviare l'app da Applicazioni e autorizzare l'automazione di Microsoft Word, se richiesta.

La build utilizza un runner macOS Apple Silicon; l'app è firmata in modalità ad-hoc e **non** notarizzata da Apple. Gatekeeper può chiedere un'autorizzazione specifica in **Impostazioni di Sistema → Privacy e sicurezza**. Non disattivare le protezioni globalmente.

Il codice compilato proviene dal tag selezionato, mentre il workflow è ospitato nel branch `main`. Conservare un tag per ogni versione verificata.

Non caricare sul repository documenti, credenziali o catture del traffico. Il workflow distribuisce soltanto l'app compilata e il relativo checksum SHA-256. Gli artifact scadono dopo 30 giorni.

**Nota:** la compilazione automatica non verifica l'interazione reale con Word e Halley. Prima di considerare affidabile un aggiornamento, eseguire i test manuali riportati in [TESTPLAN.md](TESTPLAN.md).
