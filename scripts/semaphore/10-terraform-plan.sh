#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
STATE_DIR="${STATE_DIR:-/state}"
PLAN_FILE="${STATE_DIR}/day4.tfplan"
PLAN_JSON="${STATE_DIR}/day4-plan.json"

mkdir -p "${STATE_DIR}"
export TF_IN_AUTOMATION=1
export TF_CLI_CONFIG_FILE="${TF_CLI_CONFIG_FILE:-/terraform-plugin-cache/terraformrc}"
export CHECKPOINT_DISABLE=1

terraform -chdir="${ROOT}/terraform" init -input=false
terraform -chdir="${ROOT}/terraform" fmt -check -recursive
terraform -chdir="${ROOT}/terraform" validate
terraform -chdir="${ROOT}/terraform" plan \
  -input=false \
  -out="${PLAN_FILE}"
terraform -chdir="${ROOT}/terraform" show -json "${PLAN_FILE}" > "${PLAN_JSON}"

python3 - "${PLAN_JSON}" <<'PY'
import json
import sys

with open(sys.argv[1], "r", encoding="utf-8") as handle:
    plan = json.load(handle)

changes = plan.get("resource_changes", [])
create = [item for item in changes if "create" in item.get("change", {}).get("actions", [])]
destroy = [item for item in changes if "delete" in item.get("change", {}).get("actions", [])]

print(f"resources to create: {len(create)}")
print(f"resources to delete: {len(destroy)}")

if len(create) != 8:
    raise SystemExit(f"expected 8 resources to create, got {len(create)}")
if destroy:
    raise SystemExit("initial Day 4 plan must not delete resources")

print("Day 4 plan gate passed")
PY
