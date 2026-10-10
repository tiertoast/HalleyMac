#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
APP="$PWD/dist/HalleyMac.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
# La sintassi AppleScript viene validata in compilazione, prima di usare Halley.
# Se fallisce, il compilatore segnala la riga specifica di WordStatus.applescript.
echo "Verifica e compilazione AppleScript per Word..."
/usr/bin/osacompile -o "$APP/Contents/Resources/WordStatus.scpt" WordStatus.applescript
cp Info.plist "$APP/Contents/Info.plist"
echo "Generazione delle icone HalleyMac..."
ICON_TOOL_DIR="$(mktemp -d)"
trap 'rm -rf "$ICON_TOOL_DIR"' EXIT
xcrun swiftc -parse-as-library -O -framework AppKit IconFactory.swift -o "$ICON_TOOL_DIR/halley-icons"
"$ICON_TOOL_DIR/halley-icons" "$APP/Contents/Resources" "Assets/AppIconApproved_1024.webp"
xcrun swiftc -O -framework AppKit -framework Carbon HalleyCore.swift HalleyDocumentStore.swift HalleyAboutWindow.swift HalleyPreferencesWindow.swift main.swift -o "$APP/Contents/MacOS/HalleyMac"
# Optional local ad-hoc signature; not for distribution as a notarized application.
codesign --force --deep --sign - "$APP"
echo "App creata: $APP"
echo "Compilazione completata. Per installare in /Applications: bash ./install.sh"
