#!/bin/bash
# Suite 0.6.1: ora parte della suite XCTest (Package.swift). Mantenuto per compatibilità.
set -euo pipefail
cd "$(dirname "$0")/.."
HALLEYMAC_TEST_FILTER='HalleyUploadOutcomeTests|ProtectedOperationTests|ConcurrentSessionTests|SessionStatusTests|MidnightReminderTests|HalleyMacTests\.CoreTests' exec bash scripts/test_all.sh
