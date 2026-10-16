#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
for suite in test_0.6.1 test_signature_0.7 test_local_signature_input_0.7 \
  test_signum_local_0.7 test_cades_upload_offline_0.7 test_cades_receipt_offline_0.7 \
  test_cades_return_offline_0.7; do
  bash "scripts/$suite.sh"
done
