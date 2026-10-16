#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

# Build esplicitamente opzionale per la sola prova locale. Signum resta un
# repository separato, non viene incorporato come codice duplicato in HalleyMac.
SIGNUM_SOURCE_DIR="${SIGNUM_SOURCE_DIR:-$PWD/../Signum}"
if [[ ! -f "$SIGNUM_SOURCE_DIR/Package.swift" ]]; then
  echo "ERRORE: non trovo Signum in $SIGNUM_SOURCE_DIR" >&2
  echo "Indica la directory con: SIGNUM_SOURCE_DIR=/percorso/Signum bash scripts/build_signum_bridge_0.7.sh" >&2
  exit 1
fi
if [[ ! -f dist/HalleyMac.app/Contents/MacOS/HalleyMac ]]; then
  echo "ERRORE: prima esegui HALLEYMAC_SIGNUM_LOCAL_TEST=1 bash build.sh" >&2
  exit 1
fi

TEMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TEMP_DIR"' EXIT
mkdir -p "$TEMP_DIR/Sources/HalleySignumBridge"
cp Tools/SignumBridge/main.swift "$TEMP_DIR/Sources/HalleySignumBridge/main.swift"
ln -s "$(cd "$SIGNUM_SOURCE_DIR" && pwd -P)" "$TEMP_DIR/Signum"
cat > "$TEMP_DIR/Package.swift" <<'SWIFT'
// swift-tools-version: 5.9
import PackageDescription
let package = Package(
    name: "HalleySignumBridge",
    platforms: [.macOS(.v13)],
    dependencies: [.package(path: "Signum")],
    targets: [.executableTarget(
        name: "HalleySignumBridge",
        dependencies: [.product(name: "SignumCore", package: "Signum")],
        linkerSettings: [.linkedFramework("AppKit")])]
)
SWIFT
xcrun swift build --arch arm64 --package-path "$TEMP_DIR" --scratch-path "$TEMP_DIR/.build" -c release --product HalleySignumBridge
BIN_DIR="$(xcrun swift build --arch arm64 --package-path "$TEMP_DIR" --scratch-path "$TEMP_DIR/.build" -c release --show-bin-path)"
APP="$PWD/dist/HalleyMac.app"
mkdir -p "$APP/Contents/Helpers" "$APP/Contents/Resources"
cp "$SIGNUM_SOURCE_DIR/LICENSE" "$APP/Contents/Resources/Signum-LICENSE-Apache-2.0.txt"
cp "$BIN_DIR/HalleySignumBridge" "$APP/Contents/Helpers/HalleySignumBridge"
chmod 755 "$APP/Contents/Helpers/HalleySignumBridge"
codesign --force --sign - "$APP/Contents/Helpers/HalleySignumBridge"
codesign --force --deep --sign - "$APP"
echo "OK: helper Signum locale creato e incorporato; nessuna firma né upload eseguiti."
