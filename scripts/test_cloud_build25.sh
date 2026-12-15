#!/bin/bash
# Regressione Build 25: ora coincide con la suite completa. Mantenuto per compatibilità.
set -euo pipefail
cd "$(dirname "$0")/.."
exec bash scripts/test_all.sh
