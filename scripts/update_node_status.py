#!/usr/bin/env python3
import argparse
import json
import os
import sys
import urllib.error
import urllib.parse
import urllib.request
from datetime import datetime, timezone


def required_env(name):
    value = os.environ.get(name, "").strip()
    if not value:
        raise RuntimeError(f"missing environment variable: {name}")
    return value


NETBOX_URL = required_env("NETBOX_URL").rstrip("/")
NETBOX_TOKEN = required_env("NETBOX_API_TOKEN")
CLUSTER_NAME = required_env("NETBOX_CLUSTER_NAME")


def api_request(method, path, payload=None):
    body = None
    headers = {
        "Authorization": f"Bearer {NETBOX_TOKEN}",
        "Accept": "application/json",
    }
    if payload is not None:
        body = json.dumps(payload).encode("utf-8")
        headers["Content-Type"] = "application/json"
    request = urllib.request.Request(
        f"{NETBOX_URL}{path}",
        data=body,
        headers=headers,
        method=method,
    )
    try:
        with urllib.request.urlopen(request, timeout=30) as response:
            raw = response.read()
            return json.loads(raw.decode("utf-8")) if raw else None
    except urllib.error.HTTPError as exc:
        detail = exc.read().decode("utf-8", errors="replace")
        raise RuntimeError(
            f"NetBox API {method} {path} failed: {exc.code} {detail}"
        ) from exc


def api_list(path):
    output = []
    next_path = path
    while next_path:
        page = api_request("GET", next_path)
        output.extend(page.get("results", []))
        next_url = page.get("next")
        if next_url:
            parsed = urllib.parse.urlparse(next_url)
            next_path = parsed.path + "?" + parsed.query
        else:
            next_path = None
    return output


def exact_one(items, field, expected, label):
    matches = [item for item in items if str(item.get(field)) == expected]
    if len(matches) != 1:
        raise RuntimeError(f"expected one {label} named {expected!r}, found {len(matches)}")
    return matches[0]


def custom_value(value):
    if isinstance(value, dict):
        value = value.get("value", "")
    return str(value or "").strip()


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--nodes-json", required=True)
    parser.add_argument(
        "--status",
        required=True,
        choices=["staged", "active", "offline"],
    )
    parser.add_argument("--kubernetes-version", default="")
    args = parser.parse_args()

    with open(args.nodes_json, "r", encoding="utf-8") as handle:
        nodes = json.load(handle)
    expected_ids = {str(node["instance_id"]) for node in nodes.values()}

    clusters = api_list(
        "/api/virtualization/clusters/?"
        + urllib.parse.urlencode({"name": CLUSTER_NAME, "limit": 100})
    )
    cluster = exact_one(clusters, "name", CLUSTER_NAME, "cluster")
    vms = api_list(
        "/api/virtualization/virtual-machines/?"
        + urllib.parse.urlencode({"cluster_id": cluster["id"], "limit": 200})
    )

    now = datetime.now(timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z")
    updated = []
    for vm in vms:
        current_fields = dict(vm.get("custom_fields") or {})
        instance_id = str(current_fields.get("cloud_instance_id") or "")
        if instance_id not in expected_ids:
            continue

        current_fields["node_role"] = custom_value(current_fields.get("node_role"))
        current_fields["lifecycle_status"] = args.status
        current_fields["last_sync_at"] = now
        current_fields["terraform_environment"] = "day4"
        if args.status == "active" and args.kubernetes_version:
            current_fields["kubernetes_version"] = args.kubernetes_version

        result = api_request(
            "PATCH",
            f"/api/virtualization/virtual-machines/{vm['id']}/",
            {"custom_fields": current_fields},
        )
        updated.append({
            "netbox_id": result["id"],
            "instance_id": instance_id,
            "ansible_name": current_fields.get("ansible_name"),
            "lifecycle_status": current_fields["lifecycle_status"],
            "last_sync_at": now,
        })

    if len(updated) != len(expected_ids):
        missing = sorted(expected_ids - {item["instance_id"] for item in updated})
        raise RuntimeError(f"status not updated for instance IDs: {missing}")

    print(json.dumps(updated, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        raise SystemExit(1)
