#!/bin/bash
# Ritorno CAdES offline: ora parte della suite XCTest (Package.swift). Mantenuto per compatibilità.
set -euo pipefail
cd "$(dirname "$0")/.."
HALLEYMAC_TEST_FILTER='SigningTransportTests|CAdES' exec bash scripts/test_all.sh
