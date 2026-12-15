#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
xcrun swiftc HalleyLimitedDownload.swift Tests/LimitedDownloadTests.swift -o "$TMP/limited-download-tests"
"$TMP/limited-download-tests"
