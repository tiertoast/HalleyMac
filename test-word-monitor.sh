#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
SCRIPT="$PWD/dist/HalleyMac.app/Contents/Resources/WordStatus.scpt"
if [ ! -f "$SCRIPT" ]; then
  echo "Compila prima HalleyMac con ./build.sh" >&2
  exit 1
fi
if [ $# -gt 1 ]; then
  echo "Uso: ./test-word-monitor.sh [percorso_documento.rtf]" >&2
  exit 1
fi
TARGET="${1:-/tmp/halley-documento-che-non-esiste.rtf}"
echo "Interrogo Word (nessuna comunicazione con Halley)."
/usr/bin/osascript "$SCRIPT" "$TARGET"
