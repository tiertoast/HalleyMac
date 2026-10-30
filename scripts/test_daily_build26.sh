#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
REPORT_DIR="${1:?Pass an offline report directory}"
mkdir -p "$REPORT_DIR"
bash scripts/test_cloud_build25.sh
TEMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TEMP_DIR"' EXIT
xcrun swiftc HalleySigningSessionState.swift Tools/SignumBridge/Core/BridgeSessionProtocol.swift Tests/SigningSessionTests.swift -o "$TEMP_DIR/session-tests"
"$TEMP_DIR/session-tests"
xcrun swiftc -framework AppKit -framework UserNotifications \
 HalleyCore.swift HalleyLocalSignatureInput.swift HalleySignumLocalValidation.swift \
 HalleySignumBridgeStatus.swift HalleySigningSessionState.swift Tools/SignumBridge/Core/BridgeSessionProtocol.swift \
 Tests/SigningWindowSupport.swift HalleySignumLocalCoordinator.swift \
 Tests/SigningWindowTests.swift -o "$TEMP_DIR/window-tests"
"$TEMP_DIR/window-tests" "$REPORT_DIR/signing-window-offline.png"
