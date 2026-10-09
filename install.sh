#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

if pgrep -x HalleyMac >/dev/null 2>&1; then
  echo "HalleyMac e' ancora aperto: scegli Halley > Esci nella barra dei menu, poi riprova."
  exit 2
fi

# Compila usando la versione Xcode selezionata, senza modificare la configurazione globale.
DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}" bash ./build.sh

APP="$PWD/dist/HalleyMac.app"
if [ ! -x "$APP/Contents/MacOS/HalleyMac" ]; then
  echo "ERRORE: compilazione non riuscita, eseguibile assente."
  exit 1
fi

# Il percorso stabile evita registrazioni parallele di halley:// da varie cartelle Download.
echo "Installazione in /Applications/HalleyMac.app (puo' essere richiesta la password macOS)..."
sudo /usr/bin/ditto "$APP" "/Applications/HalleyMac.app"
LSREGISTER="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
"$LSREGISTER" -f "/Applications/HalleyMac.app"
open "/Applications/HalleyMac.app"
echo "Installazione completata: /Applications/HalleyMac.app"
