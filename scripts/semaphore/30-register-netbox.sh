#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
STATE_DIR="${STATE_DIR:-/state}"
NODES_JSON="${STATE_DIR}/day4-nodes.json"

test -s "${NODES_JSON}"

python3 "${ROOT}/scripts/register_nodes.py" \
  --nodes-json "${NODES_JSON}" \
  | tee "${STATE_DIR}/day4-register.json"

printf 'NetBox registration complete; lifecycle_status=staged\n'
