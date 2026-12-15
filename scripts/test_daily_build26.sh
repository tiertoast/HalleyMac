#!/bin/bash
# Regressione offline Build 26: suite completa + screenshot della finestra di firma.
set -euo pipefail
cd "$(dirname "$0")/.."
REPORT_DIR="${1:?Pass an offline report directory}"
exec bash scripts/test_all.sh "$REPORT_DIR"
