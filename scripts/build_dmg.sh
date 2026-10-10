#!/bin/bash
# Installa dipendenze Python isolate e produce il .dmg macOS con Finder
# personalizzato. Non richiede un'interazione grafica con Finder (CI-safe).
set -euo pipefail
cd "$(dirname "$0")/.."

OUTPUT_DIR="${1:-artifacts}"
mkdir -p "$OUTPUT_DIR"
OUTPUT_DIR="$(cd "$OUTPUT_DIR" && pwd)"
APP="$PWD/dist/HalleyMac.app"
DMG="$OUTPUT_DIR/HalleyMac-0.5.0-beta-arm64.dmg"
BG="$OUTPUT_DIR/.HalleyMac-DMG-Background.png"

test -x "$APP/Contents/MacOS/HalleyMac"
test -s "$APP/Contents/Resources/AppIcon.icns"

TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/halley-dmg.XXXXXX")"
VERIFY_MOUNT="$TMP_DIR/verified"
MOUNTED=0
cleanup() {
  if [ "$MOUNTED" = 1 ]; then
    hdiutil detach "$VERIFY_MOUNT" -quiet || true
  fi
  rm -rf "$TMP_DIR"
  rm -f "$BG"
}
trap cleanup EXIT

python3 -m venv "$TMP_DIR/venv"
"$TMP_DIR/venv/bin/python" -m pip install --quiet "dmgbuild==1.6.7" "Pillow==11.3.0"
"$TMP_DIR/venv/bin/python" scripts/render_dmg_background.py "$BG"
test -s "$BG"

"$TMP_DIR/venv/bin/dmgbuild" \
  -s scripts/dmg_settings.py \
  -D "app=$APP" \
  -D "background=$BG" \
  "HalleyMac 0.5 Beta" "$DMG"

test -s "$DMG"
hdiutil imageinfo "$DMG" >/dev/null

# Verifica integrità contenuti: app, Applications e layout Finder.
mkdir -p "$VERIFY_MOUNT"
hdiutil attach "$DMG" -readonly -nobrowse -mountpoint "$VERIFY_MOUNT" -quiet
MOUNTED=1
test -x "$VERIFY_MOUNT/HalleyMac.app/Contents/MacOS/HalleyMac"
test -L "$VERIFY_MOUNT/Applications"
test "$(readlink "$VERIFY_MOUNT/Applications")" = "/Applications"
test -s "$VERIFY_MOUNT/.DS_Store"
test -d "$VERIFY_MOUNT/.background"
hdiutil detach "$VERIFY_MOUNT" -quiet
MOUNTED=0

(cd "$OUTPUT_DIR" && shasum -a 256 "$(basename "$DMG")" > DMG_SHA256SUMS.txt)
echo "DMG pronto e verificato: $DMG"
