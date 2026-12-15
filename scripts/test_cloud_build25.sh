#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
bash scripts/test_0.6.1.sh
bash scripts/test_cades_return_offline_0.7.sh
bash scripts/test_limited_download.sh
TEMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TEMP_DIR"' EXIT
xcrun swiftc HalleySignumBridgeStatus.swift Tests/SignumBridgeStatusTests.swift -o "$TEMP_DIR/bridge-status"
"$TEMP_DIR/bridge-status"
