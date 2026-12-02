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
ROLE_CONTROL_NAME = required_env("NETBOX_ROLE_CONTROL")
ROLE_WORKER_NAME = required_env("NETBOX_ROLE_WORKER")
TAG_SLUG = required_env("NETBOX_TAG")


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
        next_path = urllib.parse.urlparse(next_url).path + "?" + urllib.parse.urlparse(next_url).query if next_url else None
    return output


def exact_one(items, field, expected, label):
    matches = [item for item in items if str(item.get(field)) == expected]
    if len(matches) != 1:
        raise RuntimeError(f"expected one {label} named {expected!r}, found {len(matches)}")
    return matches[0]


def epoch_now():
    return datetime.now(timezone.utc).replace(microsecond=0).isoformat().replace("+00:00", "Z")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--nodes-json", required=True)
    args = parser.parse_args()

    with open(args.nodes_json, "r", encoding="utf-8") as handle:
        nodes = json.load(handle)
    if not isinstance(nodes, dict) or not nodes:
        raise RuntimeError("nodes JSON must be a non-empty object")

    clusters = api_list(
        "/api/virtualization/clusters/?"
        + urllib.parse.urlencode({"name": CLUSTER_NAME, "limit": 100})
    )
    cluster = exact_one(clusters, "name", CLUSTER_NAME, "cluster")

    roles = api_list("/api/dcim/device-roles/?vm_role=true&limit=100")
    control_role = exact_one(roles, "name", ROLE_CONTROL_NAME, "role")
    worker_role = exact_one(roles, "name", ROLE_WORKER_NAME, "role")

    tags = api_list(
        "/api/extras/tags/?"
        + urllib.parse.urlencode({"slug": TAG_SLUG, "limit": 100})
    )
    tag = exact_one(tags, "slug", TAG_SLUG, "tag")

    existing = api_list(
        "/api/virtualization/virtual-machines/?"
        + urllib.parse.urlencode({"cluster_id": cluster["id"], "limit": 200})
    )
    by_instance = {
        item.get("custom_fields", {}).get("cloud_instance_id"): item
        for item in existing
        if item.get("custom_fields", {}).get("cloud_instance_id")
    }

    now = epoch_now()
    results = []
    for ansible_name, node in sorted(nodes.items()):
        instance_id = str(node["instance_id"])
        public_ip = str(node["public_ip"])
        private_ip = str(node["private_ip"])
        role_key = str(node["node_role"])
        if role_key == "control-plane":
            role = control_role
        elif role_key == "worker":
            role = worker_role
        else:
            raise RuntimeError(f"unsupported node_role for {ansible_name}: {role_key}")

        name_suffix = "".join(ch for ch in instance_id if ch.isalnum())[-6:]
        vm_name = f"{CLUSTER_NAME}-{ansible_name}-{name_suffix}"

        current = by_instance.get(instance_id)
        existing_tag_ids = [item["id"] for item in (current or {}).get("tags", [])]
        tag_ids = sorted(set(existing_tag_ids + [tag["id"]]))

        payload = {
            "name": vm_name,
            "cluster": cluster["id"],
            "role": role["id"],
            "status": "active",
            "tags": tag_ids,
            "description": "Managed by Terraform through Semaphore",
            "custom_fields": {
                "ansible_name": ansible_name,
                "node_role": role_key,
                "cloud_instance_id": instance_id,
                "private_ip": private_ip if "/" in private_ip else f"{private_ip}/32",
                "public_ip": public_ip if "/" in public_ip else f"{public_ip}/32",
                "lifecycle_status": "staged",
                "last_sync_at": now,
                "kubernetes_version": "",
                "terraform_environment": "day4",
            },
        }

        if current:
            vm = api_request(
                "PATCH",
                f"/api/virtualization/virtual-machines/{current['id']}/",
                payload,
            )
            action = "updated"
        else:
            vm = api_request(
                "POST",
                "/api/virtualization/virtual-machines/",
                payload,
            )
            action = "created"

        results.append({
            "ansible_name": ansible_name,
            "netbox_id": vm["id"],
            "vm_name": vm["name"],
            "instance_id": instance_id,
            "public_ip": public_ip,
            "private_ip": private_ip,
            "node_role": role_key,
            "lifecycle_status": "staged",
            "action": action,
        })

    print(json.dumps(results, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        raise SystemExit(1)
