#!/bin/bash
# Sviluppo CAdES 0.7: ora coincide con la suite completa. Mantenuto per compatibilità.
set -euo pipefail
cd "$(dirname "$0")/.."
exec bash scripts/test_all.sh
