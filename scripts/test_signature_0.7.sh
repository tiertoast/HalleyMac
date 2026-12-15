#!/bin/bash
# Firma 0.7: ora parte della suite XCTest (Package.swift). Mantenuto per compatibilità.
set -euo pipefail
cd "$(dirname "$0")/.."
HALLEYMAC_TEST_FILTER='SignatureCoreTests' exec bash scripts/test_all.sh
