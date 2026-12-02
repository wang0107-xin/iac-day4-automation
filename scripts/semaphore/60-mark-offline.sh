#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
STATE_DIR="${STATE_DIR:-/state}"
NODES_JSON="${STATE_DIR}/day4-nodes.json"
STATE_LIST="${STATE_DIR}/day4-state-after-destroy.txt"

test -s "${NODES_JSON}"
test -f "${STATE_LIST}"

if grep -q . "${STATE_LIST}"; then
  echo "Terraform State still contains resources; refusing offline writeback" >&2
  exit 1
fi

python3 "${ROOT}/scripts/update_node_status.py" \
  --nodes-json "${NODES_JSON}" \
  --status offline \
  | tee "${STATE_DIR}/day4-offline.json"

python3 - "${STATE_DIR}/day4-offline.json" <<'PY'
import json
import sys

with open(sys.argv[1], "r", encoding="utf-8") as handle:
    records = json.load(handle)

if len(records) != 2:
    raise SystemExit(f"expected 2 offline records, got {len(records)}")
if any(item["lifecycle_status"] != "offline" for item in records):
    raise SystemExit("one or more nodes were not marked offline")

print("NetBox lifecycle_status=offline for both nodes")
PY
