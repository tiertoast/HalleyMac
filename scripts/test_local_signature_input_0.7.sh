#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
TEMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TEMP_DIR"' EXIT
xcrun swiftc HalleyLocalSignatureInput.swift Tests/LocalSignatureInputTests.swift -o "$TEMP_DIR/local-signature-tests"
"$TEMP_DIR/local-signature-tests"
