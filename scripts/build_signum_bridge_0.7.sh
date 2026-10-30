#!/bin/bash
set -euo pipefail
# This checkout targets Signum 0.7 Beta / HalleyMac 0.8. The old single-binary
# packager would omit the isolated worker and native libraries.
echo 'ERRORE: packager 0.7 ritirato in questa copia 0.8.' >&2
echo 'Usare python3 scripts/build_signum_0.8.py --help con output e scratch separati.' >&2
exit 1
