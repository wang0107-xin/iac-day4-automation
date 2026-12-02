#!/usr/bin/env bash
set -euo pipefail

: "${NETBOX_URL:?NETBOX_URL is required}"
: "${NETBOX_API_TOKEN:?NETBOX_API_TOKEN is required}"
: "${NETBOX_CLUSTER_NAME:?NETBOX_CLUSTER_NAME is required}"
: "${TF_VAR_image_id:?TF_VAR_image_id is required}"
: "${TF_VAR_ssh_cidr:?TF_VAR_ssh_cidr is required}"

export CHECKPOINT_DISABLE=1
export TF_IN_AUTOMATION=1

terraform_version="$(terraform version)"
printf '%s\n' "$terraform_version"
grep -Eq 'Terraform v1\.9\.8' <<< "$terraform_version"

ansible_version="$(ansible --version)"
printf '%s\n' "$ansible_version"
grep -Eq '\[core 2\.17\.4\]' <<< "$ansible_version"

python3 --version
command -v ssh
command -v curl
command -v jq
command -v git

test -f /keys/iac-course.pub
test -s /keys/iac-course.pub

: "${STATE_DIR:=/state}"
test -w "${STATE_DIR}"

curl -fsS \
  -H "Authorization: Bearer ${NETBOX_API_TOKEN}" \
  "${NETBOX_URL}/api/status/" \
  | python3 -c '
import json
import sys

data = json.load(sys.stdin)
assert data["netbox-version"] == "4.7.5", data["netbox-version"]
'

curl -fsS \
  -H "Authorization: Bearer ${NETBOX_API_TOKEN}" \
  "${NETBOX_URL}/api/virtualization/clusters/?name=${NETBOX_CLUSTER_NAME}&limit=10" \
  | python3 -c '
import json
import sys

data = json.load(sys.stdin)
assert len(data["results"]) == 1, len(data["results"])
'

printf 'Day 4 platform preflight passed\n'
