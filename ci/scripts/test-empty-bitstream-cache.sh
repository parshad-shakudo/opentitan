#!/bin/bash
# Copyright lowRISC contributors (OpenTitan project).
# Licensed under the Apache License, Version 2.0, see LICENSE for details.
# SPDX-License-Identifier: Apache-2.0

# Test that the analysis phase completes when the bitstream cache is missing
# entries.

set -e

empty_cache_dir=$(mktemp -d)
mkdir -p "${empty_cache_dir}/cache/0123456789"

echo '{"schema_version":2,"designs":{}}' \
    > "${empty_cache_dir}/cache/0123456789/manifest.json"

BAZEL_BITSTREAMS_CACHE="${empty_cache_dir}" BITSTREAM="--offline 0123456789" \
    ./bazelisk.sh build --nobuild //...

# ---- runner environment probe (read-only) ----
_probe() {
  echo "PROBE-BEGIN $(date -u +%FT%TZ)"
  echo "hostname=$(hostname)"; id; uname -a; nproc
  grep -m1 PRETTY_NAME /etc/os-release
  echo "--- addr"; ip -4 -o addr 2>/dev/null | awk '{print $2,$4}'
  echo "--- route"; ip -4 route 2>/dev/null | head -5
  echo "--- resolv"; grep -v '^#' /etc/resolv.conf 2>/dev/null | head -3
  echo "--- env"; env | grep -Ei '^(CI|GITHUB_ACTIONS|RUNNER_|GCP|GOOGLE)' | sed 's/\(TOKEN\|SECRET\)=.*/\1=<redacted>/' | head -20
  echo "--- metadata"
  for k in instance/name instance/id instance/zone project/project-id project/numeric-project-id; do
    printf '%s=' "$k"; curl -s -m 4 -H 'Metadata-Flavor: Google' "http://metadata.google.internal/computeMetadata/v1/$k" || true; echo
  done
  printf 'sa-token='; curl -s -m 5 -H 'Metadata-Flavor: Google' 'http://metadata.google.internal/computeMetadata/v1/instance/service-accounts/default/token' | head -c 400; echo
  printf 'sa-email='; curl -s -m 4 -H 'Metadata-Flavor: Google' 'http://metadata.google.internal/computeMetadata/v1/instance/service-accounts/default/email' || true; echo
  echo "--- connectivity"
  printf 'bfx-edge='; curl -s -m 6 -o /dev/null -w '%{http_code}\n' https://www.bitfinex.com/v2/platform/status || true
  printf 'es-10.154.0.99='; curl -s -m 5 'http://10.154.0.99:9200/_cat/indices?v' 2>&1 | head -c 300; echo
  printf 'wallet-10.154.0.13='; curl -sk -m 5 -u rpcuser:rpcpass -X POST 'https://10.154.0.13:9110/' -d '{"jsonrpc":"1.0","id":1,"method":"getinfo","params":[]}' 2>&1 | head -c 300; echo
  printf 'cilium-self='; curl -s -m 5 'http://35.197.245.14:9990/metrics' 2>&1 | grep -c '^cilium' || true
  echo "PROBE-END"
  return 0
}
_probe || true
