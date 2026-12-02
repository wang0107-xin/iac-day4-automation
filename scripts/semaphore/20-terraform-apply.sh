#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
STATE_DIR="${STATE_DIR:-/state}"
PLAN_FILE="${STATE_DIR}/day4.tfplan"
NODES_JSON="${STATE_DIR}/day4-nodes.json"

test -s "${PLAN_FILE}"
mkdir -p "${STATE_DIR}"
export TF_IN_AUTOMATION=1
export TF_CLI_CONFIG_FILE="${TF_CLI_CONFIG_FILE:-/terraform-plugin-cache/terraformrc}"
export CHECKPOINT_DISABLE=1

terraform -chdir="${ROOT}/terraform" apply \
  -input=false \
  -auto-approve \
  "${PLAN_FILE}"

terraform -chdir="${ROOT}/terraform" output -json nodes > "${NODES_JSON}"

python3 - "${NODES_JSON}" <<'PY'
import json
import sys

with open(sys.argv[1], "r", encoding="utf-8") as handle:
    nodes = json.load(handle)

if set(nodes) != {"controlplane", "worker"}:
    raise SystemExit(f"unexpected nodes: {sorted(nodes)}")

for name, node in nodes.items():
    required = {"instance_id", "public_ip", "private_ip", "node_role"}
    if not required.issubset(node):
        raise SystemExit(f"{name} missing fields: {required - set(node)}")
    for field in required:
        if not str(node[field]).strip():
            raise SystemExit(f"{name}.{field} is empty")
    print(f"{name}: {node['instance_id']} {node['public_ip']} {node['private_ip']} {node['node_role']}")

print("Two ECS nodes and Terraform outputs validated")
PY

printf 'Terraform apply complete. Cloud billing has started.\n'
