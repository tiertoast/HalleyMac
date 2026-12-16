#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
APP="${HALLEYMAC_BUILD_APP:-$PWD/dist/HalleyMac.app}"
if [[ "$APP" == /Applications/* ]]; then
  echo "ERRORE: la compilazione non può scrivere in /Applications." >&2
  exit 1
fi
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
if [[ "${HALLEYMAC_REUSE_RESOURCES:-0}" != "1" ]]; then
# La sintassi AppleScript viene validata in compilazione, prima di usare Halley.
# Se fallisce, il compilatore segnala la riga specifica di WordStatus.applescript.
echo "Verifica e compilazione AppleScript per Word..."
/usr/bin/osacompile -o "$APP/Contents/Resources/WordStatus.scpt" WordStatus.applescript
# Mantiene licenza e avviso di copyright all'interno dell'app distribuita.
cp LICENSE NOTICE "$APP/Contents/Resources/"
echo "Generazione del simbolo della barra dei menu..."
ICON_TOOL_DIR="$(mktemp -d)"
trap 'rm -rf "$ICON_TOOL_DIR"' EXIT
xcrun swiftc -parse-as-library -O -framework AppKit IconFactory.swift HalleyCometGeometry.swift -o "$ICON_TOOL_DIR/halley-icons"
"$ICON_TOOL_DIR/halley-icons" "$APP/Contents/Resources"
# Icona dell'app: documento Icon Composer (Liquid Glass su macOS 26+, .icns per i
# sistemi precedenti). actool genera AppIcon.icns e Assets.car.
echo "Compilazione icona (Icon Composer)..."
xcrun actool Assets/AppIcon.icon --compile "$APP/Contents/Resources" --platform macosx \
  --target-device mac --minimum-deployment-target "12.0" --app-icon AppIcon \
  --output-partial-info-plist "$ICON_TOOL_DIR/icon-partial.plist" >/dev/null
for ICON_OUTPUT in AppIcon.icns Assets.car; do
  test -s "$APP/Contents/Resources/$ICON_OUTPUT" || { echo "ERRORE: actool non ha prodotto $ICON_OUTPUT" >&2; exit 1; }
done
fi
cp Info.plist "$APP/Contents/Info.plist"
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
# App universale: un binario per Apple Silicon e uno per Intel, uniti con lipo.
ARCHS=(arm64 x86_64)
SLICE_DIR="$(mktemp -d)"
trap 'rm -rf "$SLICE_DIR" ${ICON_TOOL_DIR:+"$ICON_TOOL_DIR"}' EXIT
for ARCH in "${ARCHS[@]}"; do
echo "Compilazione $ARCH..."
xcrun swiftc -target "${ARCH}-apple-macosx${MIN_MACOS}" -O ${SIGNUM_SWIFT_FLAGS[@]+"${SIGNUM_SWIFT_FLAGS[@]}"} \
  -framework AppKit -framework Carbon -framework UserNotifications -framework Security \
  HalleyCore.swift HalleySignatureCore.swift HalleySigningTransport.swift HalleyCAdESHTTPDiagnostics.swift HalleyCAdESReturnContext.swift HalleyCAdESReturnCoordinator.swift HalleyCAdESUploadState.swift HalleyCAdESUploadKeychain.swift HalleyCAdESStorage.swift HalleyLocalSignatureInput.swift HalleyLocalSignatureBatch.swift HalleyInstructionShape.swift HalleySignumLocalValidation.swift HalleySignumBridgeStatus.swift HalleySigningSessionState.swift Tools/SignumBridge/Core/BridgeSessionProtocol.swift HalleySignumLocalCoordinator.swift HalleyUploadOutcome.swift HalleySessionRegistry.swift HalleySessionStatusSummary.swift HalleyLimitedDownload.swift \
  HalleyMidnightReminderPolicy.swift \
  HalleyProtectedOperation.swift \
  HalleyOperationKeychain.swift HalleyDocumentStore.swift \
  HalleyEventLogger.swift HalleyNotificationService.swift \
  HalleyAboutWindow.swift HalleyCometGeometry.swift HalleyPreferencesWindow.swift \
  HalleyAppDelegate.swift HalleyAppDelegate+Menu.swift HalleyAppDelegate+Recovery.swift \
  HalleyAppDelegate+Instructions.swift HalleyAppDelegate+Word.swift HalleyAppDelegate+Upload.swift HalleyAppDelegate+CAdES.swift HalleyAppDelegate+Batch.swift main.swift \
  -o "$SLICE_DIR/HalleyMac-$ARCH"
done
/usr/bin/lipo -create "${ARCHS[@]/#/$SLICE_DIR/HalleyMac-}" -output "$APP/Contents/MacOS/HalleyMac"
# Verifica il requisito del Mach-O reale, non soltanto quello dichiarato nel plist.
BUILT_ARCHS="$(/usr/bin/lipo -archs "$APP/Contents/MacOS/HalleyMac" | tr ' ' '\n' | sort | xargs)"
if [ "$BUILT_ARCHS" != "$(printf '%s\n' "${ARCHS[@]}" | sort | xargs)" ]; then
  echo "ERRORE: architetture del binario «$BUILT_ARCHS» invece di «${ARCHS[*]}»."
  exit 1
fi
for ARCH in "${ARCHS[@]}"; do
BUILT_MIN_MACOS="$(/usr/bin/otool -arch "$ARCH" -l "$APP/Contents/MacOS/HalleyMac" | /usr/bin/awk '/cmd LC_BUILD_VERSION/ { found=1; next } found && $1=="minos" { print $2; exit }')"
if [ "$BUILT_MIN_MACOS" != "$MIN_MACOS" ]; then
  echo "ERRORE: la parte $ARCH richiede macOS ${BUILT_MIN_MACOS:-sconosciuto} invece di $MIN_MACOS."
  exit 1
fi
done
echo "Compatibilità Mach-O verificata: ${ARCHS[*]} (universale), macOS >= $MIN_MACOS."
# Firma ad-hoc locale; per la notarizzazione occorre una firma Developer ID.
if [[ "${HALLEYMAC_REUSE_RESOURCES:-0}" == "1" ]]; then
  codesign --force --sign - "$APP"
else
  codesign --force --deep --sign - "$APP"
fi
echo "App creata: $APP"
if [[ "${HALLEYMAC_CADES_RETURN_EXPERIMENTAL:-0}" == "1" ]]; then
  echo "Per il bundle completo Build26 usare scripts/build_signum_0.8.py; nessuna installazione automatica."
else
  echo "Compilazione completata. Per installare in /Applications: bash ./install.sh"
fi
