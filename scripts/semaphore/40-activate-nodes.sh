#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
STATE_DIR="${STATE_DIR:-/state}"
NODES_JSON="${STATE_DIR}/day4-nodes.json"

test -s "${NODES_JSON}"

python3 "${ROOT}/scripts/update_node_status.py" \
  --nodes-json "${NODES_JSON}" \
  --status active \
  --kubernetes-version "1.30.4" \
  | tee "${STATE_DIR}/day4-active.json"

printf 'NetBox lifecycle_status=active\n'
