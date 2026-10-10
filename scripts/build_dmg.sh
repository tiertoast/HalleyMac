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
BG=""

test -x "$APP/Contents/MacOS/HalleyMac"
test -s "$APP/Contents/Resources/AppIcon.icns"

TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/halley-dmg.XXXXXX")"
BG="$TMP_DIR/background.tiff"
VERIFY_MOUNT="$TMP_DIR/verified"
MOUNTED=0
cleanup() {
  if [ "$MOUNTED" = 1 ]; then
    hdiutil detach "$VERIFY_MOUNT" -quiet || true
  fi
  rm -rf "$TMP_DIR"
  # Tutte le immagini temporanee sono già rimosse con TMP_DIR.
}
trap cleanup EXIT

python3 -m venv "$TMP_DIR/venv"
"$TMP_DIR/venv/bin/python" -m pip install --quiet "dmgbuild==1.6.7" "Pillow==11.3.0"
"$TMP_DIR/venv/bin/python" scripts/render_dmg_background.py \
  "$TMP_DIR/background.png" "$TMP_DIR/background@2x.png"
/usr/bin/tiffutil -cathidpicheck "$TMP_DIR/background.png" \
  "$TMP_DIR/background@2x.png" -out "$BG"
test -s "$BG"
/usr/bin/tiffutil -info "$BG"

echo "[DMG] Preparazione immagine con dmgbuild..."
"$TMP_DIR/venv/bin/dmgbuild" \
  -s scripts/dmg_settings.py \
  -D "app=$APP" \
  -D "background=$BG" \
  "HalleyMac 0.5 Beta" "$DMG"

echo "[DMG] Verifico il file creato..."
test -s "$DMG"
hdiutil imageinfo "$DMG" >/dev/null
echo "[DMG] Immagine valida; verifico il montaggio..."

# Verifica integrità contenuti: app, Applications e layout Finder.
mkdir -p "$VERIFY_MOUNT"
hdiutil attach "$DMG" -readonly -nobrowse -mountpoint "$VERIFY_MOUNT"
MOUNTED=1
echo "[DMG] Contenuto volume:"
/bin/ls -la "$VERIFY_MOUNT"
echo "[DMG] Eseguibile..."
test -x "$VERIFY_MOUNT/HalleyMac.app/Contents/MacOS/HalleyMac"
echo "[DMG] Collegamento Applicazioni..."
test -L "$VERIFY_MOUNT/Applications"
test "$(readlink "$VERIFY_MOUNT/Applications")" = "/Applications"
echo "[DMG] Configurazione Finder..."
test -s "$VERIFY_MOUNT/.DS_Store"
echo "[DMG] Risorse sfondo..."
/bin/ls -l "$VERIFY_MOUNT/.background.tiff"
test -s "$VERIFY_MOUNT/.background.tiff"
hdiutil detach "$VERIFY_MOUNT" -quiet
MOUNTED=0

(cd "$OUTPUT_DIR" && shasum -a 256 "$(basename "$DMG")" > DMG_SHA256SUMS.txt)
echo "DMG pronto e verificato: $DMG"
