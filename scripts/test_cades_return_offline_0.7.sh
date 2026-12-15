#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
xcrun swiftc HalleySigningTransport.swift Tests/SigningTransportTests.swift -o "$TMP/transport"
"$TMP/transport"
xcrun swiftc HalleyCore.swift HalleySignatureCore.swift HalleySigningTransport.swift \
  HalleyLocalSignatureInput.swift HalleyCAdESReturnContext.swift Tests/CAdESReturnContextTests.swift -o "$TMP/context"
"$TMP/context"
xcrun swiftc -D HALLEYMAC_CADES_RETURN_EXPERIMENTAL HalleyCore.swift HalleySignatureCore.swift \
  HalleySigningTransport.swift HalleyCAdESUploadState.swift HalleyLocalSignatureInput.swift HalleyCAdESUploadKeychain.swift \
  HalleyCAdESHTTPDiagnostics.swift HalleyCAdESReturnContext.swift HalleyCAdESReturnCoordinator.swift \
  Tests/CAdESReturnCoordinatorTests.swift -o "$TMP/coordinator"
"$TMP/coordinator"
xcrun swiftc HalleySigningTransport.swift HalleyCAdESHTTPDiagnostics.swift \
  Tests/CAdESHTTPDiagnosticsTests.swift -o "$TMP/diagnostics"
"$TMP/diagnostics"
for TEST in CAdESArg8ZeroIntegrationTests CAdESServerPathTests CAdESSignedFilenameTests CAdESHalleyCloudInstructionsTests; do
  xcrun swiftc HalleyCore.swift HalleyLocalSignatureInput.swift HalleySignatureCore.swift \
    HalleySigningTransport.swift HalleyCAdESReturnContext.swift "Tests/$TEST.swift" -o "$TMP/$TEST"
  "$TMP/$TEST"
done
