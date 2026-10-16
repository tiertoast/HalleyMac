#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
xcrun swiftc HalleyCore.swift HalleySignatureCore.swift HalleySigningTransport.swift HalleyCAdESUploadState.swift \
    HalleyCAdESUploadSimulator.swift Tests/CAdESUploadOfflineTests.swift \
    -o "$TMP/cades-offline"
"$TMP/cades-offline"
