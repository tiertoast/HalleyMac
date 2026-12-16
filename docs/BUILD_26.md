# HalleyMac 0.8.0 — Build 26

Versione privata **universale (Apple Silicon e Intel)**: Word, protocollo `halley://`, sessioni/notifiche,
recupero e firma CAdES con restituzione Cloud. Build24 ha introdotto OpenSC,
Build25 ha riattivato Cloud, Build26 ha unificato la finestra di firma.
Lo sviluppatore conferma installazione e ciclo Cloud riusciti sulla26.
L'integrazione Git esegue test offline, senza nuove firme/upload.

## Provenienza

- Base `d3b12ac856ed32735ffe062a8973b4cb9510ca02`: comprende tutti i sette
  commit sperimentali, conservati nella storia di main senza duplicazioni.
- Signum0.7 Beta14: `09316e046a4dd101ce74410a6eeccee6911d4783`.
- OpenSSL3.5.6, libxml2 2.15.4, xmlsec1.3.12: URL/SHA256 fissati nella ricetta
  `scripts/prepare_signum_native_0.8.py`; licenze incluse nel bundle.
- ZIP26 validato, conservato localmente: SHA256
  `fd167f705bc10d573c77aa1067f825dcbf3bc38d96998249d797169ae1f3bd68`.
- Sorgenti app/bridge integralmente corrispondenti alla26 validata. Adeguamenti
  per Git limitati a documentazione, esclusioni e packager completo da sorgente.

## Build completa da sorgente

Mac Apple Silicon con Rosetta (la parte Intel si compila in cross e si
testa sotto Rosetta), Xcode/Swift tools5.9+, Python3.9+, make, Perl, cmake,
pkg-config in `/opt/homebrew/bin/pkg-config`. App principale macOS12+; **firma/runtime
Signum macOS13+**. Preparare separatamente il checkout pulito `tiertoast/Signum`
al commit indicato, senza modificarlo. Output/scratch nuovi fuori /Applications.

```sh
# 1. Librerie native (OpenSSL, libxml2, xmlsec) per ciascuna architettura, poi unite
python3 scripts/prepare_signum_native_0.8.py download --archives /percorso/native-archives
python3 scripts/prepare_signum_native_0.8.py build --arch arm64 \
  --archives /percorso/native-archives --output /percorso/native-arm64
python3 scripts/prepare_signum_native_0.8.py build --arch x86_64 \
  --archives /percorso/native-archives --output /percorso/native-x86_64
python3 scripts/merge_universal_prefix_0.8.py --arm64 /percorso/native-arm64/prefix \
  --x86_64 /percorso/native-x86_64/prefix --output /percorso/native-universal/prefix
# 2. Motore di verifica per la cofirma (FreeType, PoDoFo, signum-pades-local), universale
bash scripts/build_pades_native_0.8.sh /percorso/Signum-0.7-beta \
  /percorso/native-universal/prefix /percorso/pades-universal
# 3. App, bridge e worker universali
python3 scripts/build_signum_0.8.py \
  --signum-source /percorso/Signum-0.7-beta \
  --native-prefix /percorso/native-universal/prefix \
  --verification-helper /percorso/pades-universal/pades/signum-pades-local \
  --verification-prefix /percorso/pades-universal/prefix \
  --output /percorso/output/HalleyMac-0.8.app \
  --scratch /percorso/scratch-nuovo
python3 scripts/verify_signum_bundle_0.8.py --app /percorso/output/HalleyMac-0.8.app \
  --output /percorso/audit-nuovo   # entrambe le architetture; x86_64 avviata sotto Rosetta
```

Il packager verifica commit Signum e prefix nativo, compila app/bridge/worker,
abilita Cloud/CAdES, incorpora dylib/licenze con load path relativi e verifica
codesign. Registra commit/hash degli input. Non installa, avvia app, cambia
associazioni o accede al token. `build.sh` da solo non incorpora il motore.
Gli script delle build 0.7, 24, 25 e 26 sono stati rimossi nella Build 35:
restano nella storia git.

Bundle ID `io.github.tiertoast.halleymac` dalla Build 35 (prima
`it.local.halleymac.signum08`; le preferenze vengono copiate al primo avvio); firma ad-hoc,
non notarizzata. Serve OpenSC in `/Library/OpenSC/lib/opensc-pkcs11.so` con le
proprie dipendenze, **della stessa architettura del Mac** (su Intel un OpenSC
x86_64 o universale): il provider non è incluso nel bundle e il worker di firma
lo carica nella propria architettura. Configurazione hardware collaudata: OpenSC
0.27.1-367-gccfa7600f, rev`ccfa7600f`, libopensc/libeac/OpenSSL esterni;
non è un middleware autonomamente portabile su Mac pulito. Nessun fallback Bit4id.

## Test

I test offline dell'app sono una suite XCTest (`Package.swift` alla radice, cartella `Tests/`).
`Package.swift` serve solo ai test: l'app si compila sempre con `build.sh`.
Un nuovo file `.swift` alla radice entra automaticamente nei test; `test_all.sh`
controlla che sia anche nella lista di `build.sh`.

```sh
bash scripts/test_all.sh                      # tutte le suite offline, arm64 e x86_64 (Rosetta)
bash scripts/test_all.sh /percorso/report     # + screenshot della finestra di firma
swift test --filter SigningWindowTests        # una sola suite
python3 scripts/test_signum_bridge_0.8.py \
  --signum-source /percorso/Signum-0.7-beta \
  --native-prefix /percorso/native-build/prefix \
  --scratch /percorso/test-output \
  --worker /percorso/output/HalleyMac-0.8.app/Contents/Helpers/SignumPKCS11Worker \
  --verifier /percorso/output/HalleyMac-0.8.app/Contents/Helpers/signum-pades-local
# stessa cosa con --arch x86_64 per la parte Intel (sotto Rosetta)
```

Word/sessioni/recupero, trasporto CAdES simulato, consenso/IPC e dieci scenari
AppKit con helper fittizi; il test bridge copre13 casi sintetici senza discovery
reale. Il test UI richiede sessione grafica macOS. Build26 già verificata arm64,
codesign deep/strict, dipendenze relative, manifest/ZIP. DigitalDNA collaudata;
CNS separata non disponibile. [Contratto e rischi API](SIGNUM_MIGRATION_0.8.md).

## DMG di release

`scripts/build_dmg.sh` crea e verifica il DMG. Senza variabili produce quello storico 0.6.1; per la 0.8.1 l'app va copiata col nome `HalleyMac.app`:

```sh
HALLEY_DMG_APP=/percorso/HalleyMac.app HALLEY_DMG_VERSION=0.8.1 HALLEY_DMG_BUILD=34 \
HALLEY_DMG_NAME=HalleyMac-0.8.1-beta-build34-universal.dmg \
bash scripts/build_dmg.sh /percorso/cartella-nuova
```

## Installazione e rollback

Chiudere le operazioni pendenti e conservare le app precedenti. Copiare26 con
nome distinto, senza sovrascrivere0.7/25. Verificare il gestore `halley://`
prima/dopo ogni associazione esplicita tramite LaunchServices. Per rollback:
chiudere26, riassociare il percorso della25 conservata e riaprirla. Non cancellare
copie, Portachiavi, registri anti-reinvio o sessioni. Nessuna installazione/cambio
associazione nei test. Backup dei checkout e modifiche preesistenti restano
locali, fuori Git; nessun artefatto hardware/log/credenziale viene aggiunto.
