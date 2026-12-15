#!/bin/bash
# Validazione Signum locale: ora parte della suite XCTest (Package.swift). Mantenuto per compatibilità.
set -euo pipefail
cd "$(dirname "$0")/.."
HALLEYMAC_TEST_FILTER='SignumLocalValidationTests' exec bash scripts/test_all.sh
