#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

TEMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TEMP_DIR"' EXIT

echo "=== HalleyMac 0.6.1: test offline, nessuna rete/POST ==="

xcrun swiftc HalleyCore.swift HalleyUploadOutcome.swift \
  Tests/UploadOutcomeTests.swift -o "$TEMP_DIR/upload-outcome-tests"
"$TEMP_DIR/upload-outcome-tests"

xcrun swiftc HalleyCore.swift HalleyProtectedOperation.swift \
  Tests/ProtectedOperationTests.swift -o "$TEMP_DIR/protected-tests"
"$TEMP_DIR/protected-tests"

xcrun swiftc HalleyCore.swift HalleySessionRegistry.swift \
  Tests/ConcurrentSessionTests.swift -o "$TEMP_DIR/concurrent-tests"
"$TEMP_DIR/concurrent-tests"

xcrun swiftc HalleyCore.swift HalleySessionRegistry.swift \
  HalleySessionStatusSummary.swift Tests/SessionStatusTests.swift \
  -o "$TEMP_DIR/session-status-tests"
"$TEMP_DIR/session-status-tests"

xcrun swiftc HalleyCore.swift HalleySessionRegistry.swift \
  HalleyMidnightReminderPolicy.swift Tests/MidnightReminderTests.swift \
  -o "$TEMP_DIR/midnight-reminder-tests"
"$TEMP_DIR/midnight-reminder-tests"

xcrun swiftc HalleyCore.swift HalleyProtectedOperation.swift \
  HalleyDocumentStore.swift Tests/CoreTests.swift -o "$TEMP_DIR/core-tests"
"$TEMP_DIR/core-tests"

echo "OK: test offline completati. Ancora da verificare sul Mac: interruzione rete durante una POST reale e Portachiavi negato."
