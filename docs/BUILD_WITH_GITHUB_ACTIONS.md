# Compilazione e distribuzione di HalleyMac

**Italiano** · [English](BUILD_WITH_GITHUB_ACTIONS.en.md)

> **Documento storico:** i workflow GitHub Actions sono stati rimossi; oggi build e test si fanno solo in locale. Le indicazioni di release, visibilità e download seguenti sono storiche. Per la versione corrente: [Build 26](BUILD_26.md).

## Versione pubblicata

**HalleyMac 0.5.2 Beta · Build 19** è la versione consigliata, disponibile nella [GitHub pre-release](https://github.com/tiertoast/HalleyMac/releases/tag/v0.5.2-beta). La [0.5.1 Beta Build 18](https://github.com/tiertoast/HalleyMac/releases/tag/v0.5.1-beta.1) resta disponibile come versione precedente.

Per installarla **non servono Xcode né GitHub Actions** sul Mac di destinazione: scaricare [`HalleyMac-0.5.2-beta-build19-arm64.dmg`](https://github.com/tiertoast/HalleyMac/releases/download/v0.5.2-beta/HalleyMac-0.5.2-beta-build19-arm64.dmg), aprirlo e trascinare l'app in Applicazioni. Il repository è pubblico.

L'applicazione è firmata **ad-hoc**, non notarizzata; macOS può richiedere un'autorizzazione in **Impostazioni di Sistema → Privacy e sicurezza**. Non disabilitare globalmente Gatekeeper.

## Compilazione consigliata: locale

Con **Xcode** e toolchain Swift:

```bash
bash ./build.sh
# dist/HalleyMac.app
```

Per installare la build locale in `/Applications`, dopo aver chiuso l'app:

```bash
bash ./install.sh
```

Per costruire e verificare il DMG con Finder personalizzato:

```bash
bash ./scripts/build_dmg.sh artifacts
# artifacts/HalleyMac-0.5.2-beta-build19-arm64.dmg
```

La versione minima reale dell'eseguibile è verificata contro `Info.plist`, evitando il problema di compatibilità riscontrato nella Build 17. Lo script DMG richiede **Python 3.9 o superiore**, crea un ambiente virtuale temporaneo e installa da PyPI le dipendenze necessarie. Su Python 3.9 utilizza `dmgbuild 1.6.5`; da Python 3.10 utilizza `dmgbuild 1.6.7`. Il packaging usa `tiffutil`, `dmgbuild` e `hdiutil` e controlla l'integrità del volume creato.

Test offline:

```bash
xcrun swiftc HalleyCore.swift HalleyDocumentStore.swift Tests/CoreTests.swift -o /tmp/halley-core-tests
/tmp/halley-core-tests
```

## GitHub Actions: solo su richiesta

**Nessuna compilazione parte automaticamente da push o Pull Request.** Questo evita di consumare minuti dei runner macOS per ogni modifica.

Se il budget GitHub Actions lo consente, sono disponibili due workflow **manuali**:

- **Verifica HalleyMac 0.5.1 Beta (manuale)**: test, build dell'app, ZIP e DMG. Avvio tramite **Actions → Verifica HalleyMac 0.5.1 Beta (manuale) → Run workflow**.
- **Build HalleyMac macOS**: compilazione ZIP di un tag selezionato. Avvio tramite **Actions → Build HalleyMac macOS → Run workflow**, indicando ad esempio `v0.5.2-beta`.

I file temporanei pubblicati come artifact dalle Actions possono scadere. Per distribuire una versione collaudata, utilizzare le **GitHub Releases** e allegare il DMG creato localmente, senza avviare una nuova compilazione cloud.

**La sola compilazione non verifica l'integrazione reale con Word e Halley.** Ripetere i controlli descritti nel [piano di regressione](TESTPLAN.md) prima di rilasciare modifiche.

La Build 19 è integrata in `main` e la pre-release 0.5.2 è pubblicata; il target `minos 12.0` viene verificato prima del packaging. La compilazione locale incorpora [LICENSE](../LICENSE) e [NOTICE](../NOTICE) nell'app a beneficio di chi riceve il DMG.

Non caricare nel repository o negli artifact documenti amministrativi, credenziali, log di rete riservati o software proprietario.
