#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
STATE_DIR="${STATE_DIR:-/state}"
DESTROY_PLAN="${STATE_DIR}/day4-destroy.tfplan"
DESTROY_JSON="${STATE_DIR}/day4-destroy.json"
export TF_IN_AUTOMATION=1
export TF_CLI_CONFIG_FILE="${TF_CLI_CONFIG_FILE:-/terraform-plugin-cache/terraformrc}"
export CHECKPOINT_DISABLE=1

terraform -chdir="${ROOT}/terraform" init \
  -input=false \
  -reconfigure

terraform -chdir="${ROOT}/terraform" plan \
  -destroy \
  -input=false \
  -out="${DESTROY_PLAN}"

terraform -chdir="${ROOT}/terraform" show -json "${DESTROY_PLAN}" > "${DESTROY_JSON}"

python3 - "${DESTROY_JSON}" <<'PY'
import json
import sys

with open(sys.argv[1], "r", encoding="utf-8") as handle:
    plan = json.load(handle)

changes = plan.get("resource_changes", [])
create = [item for item in changes if "create" in item.get("change", {}).get("actions", [])]
destroy = [item for item in changes if "delete" in item.get("change", {}).get("actions", [])]

print(f"resources to create: {len(create)}")
print(f"resources to delete: {len(destroy)}")

if create:
    raise SystemExit("destroy plan must not create resources")
if not destroy:
    raise SystemExit("destroy plan contains no resources")
if len(destroy) > 8:
    raise SystemExit(f"destroy plan unexpectedly contains {len(destroy)} resources")

print("Day 4 destroy plan gate passed")
PY

terraform -chdir="${ROOT}/terraform" apply \
  -input=false \
  -auto-approve \
  "${DESTROY_PLAN}"

STATE_LIST="${STATE_DIR}/day4-state-after-destroy.txt"
terraform -chdir="${ROOT}/terraform" state list | tee "${STATE_LIST}"

if grep -q . "${STATE_LIST}"; then
  echo "Terraform State is not empty after destroy" >&2
  exit 1
fi

printf 'Terraform destroy complete. Do not mark offline until control-plane resources are checked.\n'
