#!/usr/bin/env bash
set -euo pipefail

: "${NETBOX_URL:?NETBOX_URL is required}"
: "${NETBOX_API_TOKEN:?NETBOX_API_TOKEN is required}"
: "${NETBOX_CLUSTER_NAME:?NETBOX_CLUSTER_NAME is required}"
: "${TF_VAR_image_id:?TF_VAR_image_id is required}"
: "${TF_VAR_ssh_cidr:?TF_VAR_ssh_cidr is required}"

terraform version
terraform version | grep -Eq 'Terraform v1\.9\.8'

ansible --version
ansible --version | grep -Eq '\[core 2\.17\.4\]'

python3 --version
command -v ssh
command -v curl
command -v jq

test -f /keys/iac-course.pub
test -s /keys/iac-course.pub

curl -fsS \
  -H "Authorization: Bearer ${NETBOX_API_TOKEN}" \
  "${NETBOX_URL}/api/status/" \
  | python3 -c 'import json,sys; d=json.load(sys.stdin); assert d["netbox-version"] == "v4.7.5", d["netbox-version"]'

curl -fsS \
  -H "Authorization: Bearer ${NETBOX_API_TOKEN}" \
  "${NETBOX_URL}/api/virtualization/clusters/?name=${NETBOX_CLUSTER_NAME}&limit=10" \
  | python3 -c 'import json,sys; d=json.load(sys.stdin); assert len(d["results"]) == 1, len(d["results"])'

printf 'Day 4 platform preflight passed\n'
