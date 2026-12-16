#!/bin/bash
# Genera un DMG con finestra Finder personalizzata e verifica il volume.
set -euo pipefail
cd "$(dirname "$0")/.."

OUTPUT_DIR="${1:-artifacts}"
mkdir -p "$OUTPUT_DIR"
OUTPUT_DIR="$(cd "$OUTPUT_DIR" && pwd)"
# Versione, build e app si possono indicare con variabili d'ambiente
# (predefinito: release storica 0.6.1 Build 21 da dist/).
APP="${HALLEY_DMG_APP:-$PWD/dist/HalleyMac.app}"
EXPECTED_VERSION="${HALLEY_DMG_VERSION:-0.6.1}"
EXPECTED_BUILD="${HALLEY_DMG_BUILD:-21}"
DMG_NAME="${HALLEY_DMG_NAME:-HalleyMac-0.6.1-beta-build21-arm64.dmg}"
DMG="$OUTPUT_DIR/$DMG_NAME"
if [ -e "$DMG" ] || [ -e "$OUTPUT_DIR/DMG_SHA256SUMS.txt" ]; then
  echo "ERRORE: il DMG o il file dei checksum esiste già nella cartella $OUTPUT_DIR."
  echo "Scegli una cartella output nuova per non sovrascrivere altri rilasci."
  exit 1
fi
BG=""

test -x "$APP/Contents/MacOS/HalleyMac"
# Evita di sovrascrivere per errore una release precedente o utilizzare un bundle obsoleto.
APP_BUILD="$(/usr/libexec/PlistBuddy -c "Print :CFBundleVersion" "$APP/Contents/Info.plist")"
APP_VERSION="$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$APP/Contents/Info.plist")"
if [ "$APP_BUILD" != "$EXPECTED_BUILD" ] || [ "$APP_VERSION" != "$EXPECTED_VERSION" ]; then
  echo "ERRORE: per questo installer serve HalleyMac $EXPECTED_VERSION Build $EXPECTED_BUILD, trovato ${APP_VERSION:-?} Build ${APP_BUILD:-?}."
  exit 1
fi
# Evita di pubblicare un DMG contenente un binario costruito con il target
# della toolchain beta, anche quando Info.plist dichiara macOS 12.0.
PLIST_MIN_MACOS="$(/usr/libexec/PlistBuddy -c "Print :LSMinimumSystemVersion" "$APP/Contents/Info.plist")"
BIN_MIN_MACOS="$(/usr/bin/otool -arch all -l "$APP/Contents/MacOS/HalleyMac" | /usr/bin/awk '/cmd LC_BUILD_VERSION/ { found=1; next } found && $1=="minos" { print $2; exit }')"
if [ "$PLIST_MIN_MACOS" != "12.0" ] || [ "$BIN_MIN_MACOS" != "$PLIST_MIN_MACOS" ]; then
  echo "ERRORE: DMG bloccato: Info.plist macOS ${PLIST_MIN_MACOS:-?}, binario macOS ${BIN_MIN_MACOS:-?} (atteso 12.0)."
  exit 1
fi
echo "[DMG] Requisito macOS verificato: $BIN_MIN_MACOS."
test -s "$APP/Contents/Resources/AppIcon.icns"
test -s "$APP/Contents/Resources/LICENSE"
grep -Fq "PolyForm Noncommercial License 1.0.0" "$APP/Contents/Resources/LICENSE"
test -s "$APP/Contents/Resources/NOTICE"
grep -Fq "Required Notice: Copyright (c) 2026 Andrea Oregioni." "$APP/Contents/Resources/NOTICE"

TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/halley-dmg.XXXXXX")"
BG="$TMP_DIR/background.tiff"
VERIFY_MOUNT="$TMP_DIR/verified"
MOUNTED=0
cleanup() {
  if [ "$MOUNTED" = 1 ]; then
    hdiutil detach "$VERIFY_MOUNT" -quiet || true
  fi
  rm -rf "$TMP_DIR"
}
trap cleanup EXIT

# Compatibilità macOS: Python 3.9 di Xcode/Command Line Tools usa
# dmgbuild 1.6.5; le versioni >= 3.10 possono usare dmgbuild 1.6.7.
# Il venv isola le dipendenze e viene rimosso al termine.
PYTHON_BIN="${HALLEY_PYTHON:-python3}"
"$PYTHON_BIN" -m venv "$TMP_DIR/venv"
VENV_PYTHON="$TMP_DIR/venv/bin/python"
"$VENV_PYTHON" -c 'import sys; print("[DMG] Python: " + sys.version.split()[0])'
if ! "$VENV_PYTHON" -c 'import sys; sys.exit(0 if sys.version_info >= (3, 9) else 1)'; then
  echo "ERRORE: generazione DMG richiede Python 3.9 o superiore."
  exit 1
fi
if "$VENV_PYTHON" -c 'import sys; sys.exit(0 if sys.version_info >= (3, 10) else 1)'; then
  DMGBUILD_VERSION="1.6.7"
else
  DMGBUILD_VERSION="1.6.5"
fi
echo "[DMG] Installo dmgbuild $DMGBUILD_VERSION e Pillow 11.3.0 in un venv temporaneo..."
"$VENV_PYTHON" -m pip install --quiet "dmgbuild==$DMGBUILD_VERSION" "Pillow==11.3.0"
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
  "HalleyMac" "$DMG"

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
test -s "$VERIFY_MOUNT/HalleyMac.app/Contents/Resources/LICENSE"
test -s "$VERIFY_MOUNT/HalleyMac.app/Contents/Resources/NOTICE"
echo "[DMG] Collegamento Applicazioni..."
test -L "$VERIFY_MOUNT/Applications"
test "$(readlink "$VERIFY_MOUNT/Applications")" = "/Applications"
echo "[DMG] Configurazione Finder..."
test -s "$VERIFY_MOUNT/.DS_Store"
if test -e "$VERIFY_MOUNT/.VolumeIcon.icns"; then
  echo "ERRORE: icona personalizzata del volume ancora presente."
  exit 1
fi
echo "[DMG] Risorse sfondo..."
/bin/ls -l "$VERIFY_MOUNT/.background.tiff"
test -s "$VERIFY_MOUNT/.background.tiff"
hdiutil detach "$VERIFY_MOUNT" -quiet
MOUNTED=0

(cd "$OUTPUT_DIR" && shasum -a 256 "$(basename "$DMG")" > DMG_SHA256SUMS.txt)
echo "DMG pronto e verificato: $DMG"
