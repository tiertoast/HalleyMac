#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
xcrun swiftc HalleyCAdESReceiptPolicy.swift Tests/CAdESReceiptPolicyTests.swift -o "$TMP/cades-receipt-tests"
"$TMP/cades-receipt-tests"
