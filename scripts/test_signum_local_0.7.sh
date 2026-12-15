#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
xcrun swiftc HalleyLocalSignatureInput.swift HalleySignumLocalValidation.swift Tests/SignumLocalValidationTests.swift -o "$TMP/signum-local-tests"
"$TMP/signum-local-tests"
