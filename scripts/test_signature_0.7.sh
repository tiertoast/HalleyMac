#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
TEMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TEMP_DIR"' EXIT
xcrun swiftc HalleySignatureCore.swift HalleySigningTransport.swift Tests/SignatureCoreTests.swift -o "$TEMP_DIR/signature-tests"
"$TEMP_DIR/signature-tests"
