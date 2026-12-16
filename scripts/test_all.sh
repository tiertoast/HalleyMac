#!/bin/bash
# Tutti i test offline di HalleyMac con un solo comando: nessuna rete, token,
# Portachiavi reale o POST verso Halley.
#
#   bash scripts/test_all.sh                 # tutte le suite
#   bash scripts/test_all.sh REPORT_DIR      # salva anche lo screenshot della finestra di firma
#   HALLEYMAC_TEST_FILTER='CoreTests|SessionStatus' bash scripts/test_all.sh   # solo alcune suite
#
# I test del bridge di firma (Tools/SignumBridge) richiedono Signum e il prefisso
# nativo: si eseguono a parte con scripts/test_signum_bridge_0.8.py.
set -euo pipefail
cd "$(dirname "$0")/.."

# 1. build.sh deve compilare esattamente i sorgenti che i test coprono.
python3 -I - <<'EOF'
import pathlib, re, sys
build = pathlib.Path('build.sh').read_text()
call = build[build.index('xcrun swiftc -target'):]
call = call[:call.index('-o "$SLICE_DIR/HalleyMac-')]
built = set(re.findall(r'[\w/+]+\.swift', call))
expected = {p.name for p in pathlib.Path('.').glob('*.swift')} - {'IconFactory.swift', 'Package.swift'}
expected |= {'Tools/SignumBridge/Core/BridgeSessionProtocol.swift'}
if built != expected:
    print('ERRORE: build.sh e Package.swift non compilano gli stessi sorgenti')
    print('  solo in build.sh:', sorted(built - expected) or '-')
    print('  mancanti in build.sh:', sorted(expected - built) or '-')
    sys.exit(1)
print(f'OK: build.sh compila gli stessi {len(built)} sorgenti coperti dai test')
EOF

# 2. Suite XCTest (Package.swift → HalleyMacCore + Tests/).
# --manifest-cache none: il manifest elenca i sorgenti leggendo la cartella e
# SwiftPM ne terrebbe in cache il risultato, ignorando i nuovi file .swift.
ARGS=(test --manifest-cache none)
if [[ -n "${HALLEYMAC_TEST_FILTER:-}" ]]; then ARGS+=(--filter "$HALLEYMAC_TEST_FILTER"); fi
if [[ $# -ge 1 ]]; then
  mkdir -p "$1"
  export HALLEYMAC_WINDOW_SNAPSHOT="$(cd "$1" && pwd)/signing-window-offline.png"
fi
xcrun swift "${ARGS[@]}"

# 2b. Le stesse suite compilate per Intel (x86_64), eseguite sotto Rosetta.
#     Saltate con un filtro, con HALLEYMAC_TEST_ARM64_ONLY=1 o se Rosetta manca.
if [[ -z "${HALLEYMAC_TEST_FILTER:-}" && "${HALLEYMAC_TEST_ARM64_ONLY:-0}" != "1" && "$(uname -m)" == arm64 ]]; then
  if /usr/bin/arch -x86_64 /usr/bin/true 2>/dev/null; then
    echo "=== Suite x86_64 (Intel) sotto Rosetta ==="
    xcrun swift build --manifest-cache none --build-tests --arch x86_64 --scratch-path .build/x86_64 -q
    BUNDLE="$(find .build/x86_64 -maxdepth 4 -path '*/Debug/HalleyMacTests.xctest' | head -1)"
    unset HALLEYMAC_WINDOW_SNAPSHOT
    /usr/bin/arch -x86_64 "$(xcrun --find xctest)" "$BUNDLE"
  else
    echo "AVVISO: Rosetta non installata, suite x86_64 saltata."
  fi
fi

# 3. Analisi SAZ (Python, senza rete).
if [[ -z "${HALLEYMAC_TEST_FILTER:-}" ]]; then
  python3 -m unittest discover -s Tests -p 'test_saz_analysis.py' 2>&1 | tail -1
fi
echo "OK: test offline HalleyMac completati"
