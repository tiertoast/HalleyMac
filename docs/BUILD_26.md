# HalleyMac 0.8.0 — Build 26

Versione privata arm64: Word, protocollo `halley://`, sessioni/notifiche,
recupero e firma CAdES con restituzione Cloud. Build24 ha introdotto OpenSC,
Build25 ha riattivato Cloud, Build26 ha unificato la finestra di firma.
Lo sviluppatore conferma installazione e ciclo Cloud riusciti sulla26.
L'integrazione Git esegue test offline, senza nuove firme/upload.

## Provenienza

- Base `57fe17a8d7fbaa7aa5a0bdb2d65a978706687770`: comprende tutti i sette
  commit sperimentali, conservati nella storia di main senza duplicazioni.
- Signum0.7 Beta14: `09316e046a4dd101ce74410a6eeccee6911d4783`.
- OpenSSL3.5.6, libxml2 2.15.4, xmlsec1.3.12: URL/SHA256 fissati nella ricetta
  `scripts/prepare_signum_native_0.8.py`; licenze incluse nel bundle.
- ZIP26 validato, conservato localmente: SHA256
  `fd167f705bc10d573c77aa1067f825dcbf3bc38d96998249d797169ae1f3bd68`.
- Sorgenti app/bridge integralmente corrispondenti alla26 validata. Adeguamenti
  per Git limitati a documentazione, esclusioni e packager completo da sorgente.

## Build completa da sorgente

Mac arm64, Xcode/Swift tools5.9+, Python3.9+, make, Perl, pkg-config in
`/opt/homebrew/bin/pkg-config`. App principale macOS12+; **firma/runtime
Signum macOS13+**. Preparare separatamente il checkout pulito `tiertoast/Signum`
al commit indicato, senza modificarlo. Output/scratch nuovi fuori /Applications.

```sh
python3 scripts/prepare_signum_native_0.8.py download --archives /percorso/native-archives
python3 scripts/prepare_signum_native_0.8.py build \
  --archives /percorso/native-archives --output /percorso/native-build
python3 scripts/build_signum_0.8.py \
  --signum-source /percorso/Signum-0.7-beta \
  --native-prefix /percorso/native-build/prefix \
  --output /percorso/output/HalleyMac-0.8-OpenSC-Build26.app \
  --scratch /percorso/scratch-nuovo
```

Il packager verifica commit Signum e prefix nativo, compila app/bridge/worker,
abilita Cloud/CAdES, incorpora dylib/licenze con load path relativi e verifica
codesign. Registra commit/hash degli input. Non installa, avvia app, cambia
associazioni o accede al token. `build.sh` da solo non incorpora il motore.
`build_daily_0.8_build26.py` resta l'alternativa che riusa app/manifest25
conservati esternamente. Builder/installer24 local-only e25 sono storici.

Bundle ID `it.local.halleymac.signum08`, distinto dalla0.7; firma ad-hoc,
non notarizzata. Serve OpenSC arm64 in `/Library/OpenSC/lib/opensc-pkcs11.so`
con le proprie dipendenze. Configurazione hardware collaudata: OpenSC
0.27.1-367-gccfa7600f, rev`ccfa7600f`, libopensc/libeac/OpenSSL esterni;
non è un middleware autonomamente portabile su Mac pulito. Nessun fallback Bit4id.

## Test

I test offline dell'app sono una suite XCTest (`Package.swift` alla radice, cartella `Tests/`).
`Package.swift` serve solo ai test: l'app si compila sempre con `build.sh`.
Un nuovo file `.swift` alla radice entra automaticamente nei test; `test_all.sh`
controlla che sia anche nella lista di `build.sh`.

```sh
bash scripts/test_all.sh                      # tutte le suite offline
bash scripts/test_all.sh /percorso/report     # + screenshot della finestra di firma
swift test --filter SigningWindowTests        # una sola suite
python3 scripts/test_signum_bridge_0.8.py \
  --signum-source /percorso/Signum-0.7-beta \
  --native-prefix /percorso/native-build/prefix \
  --scratch /percorso/test-output \
  --worker /percorso/output/HalleyMac-0.8-OpenSC-Build26.app/Contents/Helpers/SignumPKCS11Worker
```

Word/sessioni/recupero, trasporto CAdES simulato, consenso/IPC e dieci scenari
AppKit con helper fittizi; il test bridge copre13 casi sintetici senza discovery
reale. Il test UI richiede sessione grafica macOS. Build26 già verificata arm64,
codesign deep/strict, dipendenze relative, manifest/ZIP. DigitalDNA collaudata;
CNS separata non disponibile. [Contratto e rischi API](SIGNUM_MIGRATION_0.8.md).

## Installazione e rollback

Chiudere le operazioni pendenti e conservare le app precedenti. Copiare26 con
nome distinto, senza sovrascrivere0.7/25. Verificare il gestore `halley://`
prima/dopo ogni associazione esplicita tramite LaunchServices. Per rollback:
chiudere26, riassociare il percorso della25 conservata e riaprirla. Non cancellare
copie, Portachiavi, registri anti-reinvio o sessioni. Nessuna installazione/cambio
associazione nei test. Backup dei checkout e modifiche preesistenti restano
locali, fuori Git; nessun artefatto hardware/log/credenziale viene aggiunto.
