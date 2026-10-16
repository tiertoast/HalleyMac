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
# Mantiene licenza e avviso di copyright all'interno dell'app distribuita.
cp LICENSE NOTICE "$APP/Contents/Resources/"
echo "Generazione delle icone HalleyMac..."
ICON_TOOL_DIR="$(mktemp -d)"
trap 'rm -rf "$ICON_TOOL_DIR"' EXIT
xcrun swiftc -parse-as-library -O -framework AppKit IconFactory.swift -o "$ICON_TOOL_DIR/halley-icons"
"$ICON_TOOL_DIR/halley-icons" "$APP/Contents/Resources" "Assets/AppIconApproved_1024.webp"
# Il tool IconFactory viene eseguito solo sul Mac di build: non è distribuito nel DMG.
# L’eseguibile distribuito deve invece avere un deployment target esplicito.
MIN_MACOS="12.0"
PLIST_MIN_MACOS="$(/usr/libexec/PlistBuddy -c "Print :LSMinimumSystemVersion" "$APP/Contents/Info.plist")"
if [ "$PLIST_MIN_MACOS" != "$MIN_MACOS" ]; then
  echo "ERRORE: LSMinimumSystemVersion ($PLIST_MIN_MACOS) diverso dal target ($MIN_MACOS)."
  exit 1
fi
# Esplicito opt-in SOLO a compile-time: build normale resta diagnostica e Word.
SIGNUM_SWIFT_FLAGS=()
if [[ "${HALLEYMAC_SIGNUM_LOCAL_TEST:-0}" == "1" ]]; then
  SIGNUM_SWIFT_FLAGS=(-D HALLEYMAC_SIGNUM_LOCAL_TEST)
fi
if [[ "${HALLEYMAC_CADES_RETURN_EXPERIMENTAL:-0}" == "1" ]]; then
  SIGNUM_SWIFT_FLAGS=(-D HALLEYMAC_SIGNUM_LOCAL_TEST -D HALLEYMAC_CADES_RETURN_EXPERIMENTAL)
fi
xcrun swiftc -target "arm64-apple-macosx${MIN_MACOS}" -O ${SIGNUM_SWIFT_FLAGS[@]+"${SIGNUM_SWIFT_FLAGS[@]}"} \
  -framework AppKit -framework Carbon -framework UserNotifications -framework Security \
  HalleyCore.swift HalleySignatureCore.swift HalleySigningTransport.swift HalleyCAdESHTTPDiagnostics.swift HalleyCAdESReturnContext.swift HalleyCAdESReturnCoordinator.swift HalleyCAdESUploadState.swift HalleyCAdESUploadSimulator.swift HalleyCAdESUploadKeychain.swift HalleyCAdESReceiptPolicy.swift HalleyLocalSignatureInput.swift HalleySignumLocalValidation.swift HalleySignumLocalCoordinator.swift HalleyUploadOutcome.swift HalleySessionRegistry.swift HalleySessionStatusSummary.swift \
  HalleyMidnightReminderPolicy.swift \
  HalleyProtectedOperation.swift \
  HalleyOperationKeychain.swift HalleyDocumentStore.swift \
  HalleyEventLogger.swift HalleyNotificationService.swift \
  HalleyAboutWindow.swift HalleyPreferencesWindow.swift main.swift \
  -o "$APP/Contents/MacOS/HalleyMac"
# Verifica il requisito del Mach-O reale, non soltanto quello dichiarato nel plist.
BUILT_MIN_MACOS="$(/usr/bin/otool -l "$APP/Contents/MacOS/HalleyMac" | /usr/bin/awk '/cmd LC_BUILD_VERSION/ { found=1; next } found && $1=="minos" { print $2; exit }')"
if [ "$BUILT_MIN_MACOS" != "$MIN_MACOS" ]; then
  echo "ERRORE: il binario richiede macOS ${BUILT_MIN_MACOS:-sconosciuto} invece di $MIN_MACOS."
  exit 1
fi
echo "Compatibilità Mach-O verificata: arm64, macOS >= $BUILT_MIN_MACOS."
# Firma ad-hoc locale; per la notarizzazione occorre una firma Developer ID.
codesign --force --deep --sign - "$APP"
echo "App creata: $APP"
if [[ "${HALLEYMAC_CADES_RETURN_EXPERIMENTAL:-0}" == "1" ]]; then
  echo "Per build completa e installazione CAdES usare scripts/build_cades_development_0.7.sh e scripts/install_cades_development_0.7.sh."
else
  echo "Compilazione completata. Per installare in /Applications: bash ./install.sh"
fi
