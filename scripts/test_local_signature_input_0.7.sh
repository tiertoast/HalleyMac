#!/bin/bash
# Input firma locale: ora parte della suite XCTest (Package.swift). Mantenuto per compatibilità.
set -euo pipefail
cd "$(dirname "$0")/.."
HALLEYMAC_TEST_FILTER='LocalSignatureInputTests' exec bash scripts/test_all.sh
