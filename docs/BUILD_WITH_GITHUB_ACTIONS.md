# Compilare HalleyMac con GitHub Actions

## HalleyMac 0.5.0 Beta — Anteprima DMG

La GitHub Action di sviluppo [Verifica HalleyMac 0.5 Beta](../.github/workflows/verify-0.5.yml), eseguita su macOS Apple Silicon, pubblica **due artifact**: `HalleyMac-0.5.0-beta-preview-arm64` (ZIP) e `HalleyMac-0.5.0-beta-installer-arm64` (DMG grafico). Apri l'ultima esecuzione conclusa con successo, scarica l'**artifact DMG**, estrai lo ZIP di GitHub e apri il file `.dmg`. Trascina `HalleyMac.app` sul collegamento **Applications** nella finestra Finder.

Il DMG utilizza uno sfondo spaziale Retina e viene costruito con `dmgbuild` e `hdiutil`. La CI monta il disco per controllare applicazione, collegamento Applications, risorse di sfondo e metadati Finder. L'aspetto reale del Finder va comunque verificato manualmente su Mac. La firma è ad-hoc e **non notarizzata da Apple**: non disattivare Gatekeeper globalmente.

**Italiano** · [English](BUILD_WITH_GITHUB_ACTIONS.en.md)

Per testare l'app su un altro Mac **non serve Xcode** sul computer di destinazione.

1. Aprire **Actions → Build HalleyMac macOS** nel repository privato.
2. Scegliere **Run workflow**, lasciare il branch **main** e impostare `version` su `v0.4.6-beta`.
3. Avviare la build e attendere il completamento con esito positivo.
4. Aprire l'esecuzione terminata e, nella sezione **Artifacts**, scaricare `HalleyMac-v0.4.6-beta-macOS-arm64`.
5. Estrarre l'archivio scaricato da GitHub, quindi `HalleyMac-v0.4.6-beta-macOS-arm64.zip`.
6. Chiudere eventuali copie di HalleyMac e copiare `HalleyMac.app` nella cartella `/Applications`.
7. Avviare l'app da Applicazioni e autorizzare l'automazione di Microsoft Word, se richiesta.

La build utilizza un runner macOS Apple Silicon; l'app è firmata in modalità ad-hoc e **non** notarizzata da Apple. Gatekeeper può chiedere un'autorizzazione specifica in **Impostazioni di Sistema → Privacy e sicurezza**. Non disattivare le protezioni globalmente.

Il codice compilato proviene dal tag selezionato, mentre il workflow è ospitato nel branch `main`. Conservare un tag per ogni versione verificata.

Non caricare sul repository documenti, credenziali o catture del traffico. Il workflow distribuisce soltanto l'app compilata e il relativo checksum SHA-256. Gli artifact scadono dopo 30 giorni.

**Nota:** la compilazione automatica non verifica l'interazione reale con Word e Halley. Prima di considerare affidabile un aggiornamento, eseguire i test manuali riportati in [TESTPLAN.md](TESTPLAN.md).
