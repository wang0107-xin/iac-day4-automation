#!/usr/bin/env python3
import json
import os
import sys
import urllib.error
import urllib.parse
import urllib.request


def required_env(name):
    value = os.environ.get(name, "").strip()
    if not value:
        raise RuntimeError(f"missing environment variable: {name}")
    return value


NETBOX_URL = required_env("NETBOX_URL").rstrip("/")
NETBOX_TOKEN = required_env("NETBOX_API_TOKEN")
CLUSTER_NAME = required_env("NETBOX_CLUSTER_NAME")
PRIVATE_KEY_FILE = os.environ.get("ANSIBLE_SSH_PRIVATE_KEY_FILE", "").strip()


def api_request(path):
    request = urllib.request.Request(
        f"{NETBOX_URL}{path}",
        headers={
            "Authorization": f"Bearer {NETBOX_TOKEN}",
            "Accept": "application/json",
        },
        method="GET",
    )
    try:
        with urllib.request.urlopen(request, timeout=30) as response:
            return json.loads(response.read().decode("utf-8"))
    except urllib.error.HTTPError as exc:
        detail = exc.read().decode("utf-8", errors="replace")
        raise RuntimeError(
            f"NetBox API GET {path} failed: {exc.code} {detail}"
        ) from exc


def api_list(path):
    output = []
    next_path = path
    while next_path:
        page = api_request(next_path)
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


def ip_only(value):
    return custom_value(value).split("/", 1)[0]


def build_inventory():
    clusters = api_list(
        "/api/virtualization/clusters/?"
        + urllib.parse.urlencode({"name": CLUSTER_NAME, "limit": 100})
    )
    cluster = exact_one(clusters, "name", CLUSTER_NAME, "cluster")
    vms = api_list(
        "/api/virtualization/virtual-machines/?"
        + urllib.parse.urlencode({"cluster_id": cluster["id"], "limit": 200})
    )

    groups = {
        "controlplane": {"hosts": []},
        "workers": {"hosts": []},
        "k8s_nodes": {"children": ["controlplane", "workers"]},
    }
    hostvars = {}

    for vm in vms:
        fields = vm.get("custom_fields") or {}
        lifecycle = custom_value(fields.get("lifecycle_status"))
        if lifecycle not in {"staged", "active"}:
            continue

        ansible_name = custom_value(fields.get("ansible_name"))
        public_ip = ip_only(fields.get("public_ip"))
        private_ip = ip_only(fields.get("private_ip"))
        node_role = custom_value(fields.get("node_role"))
        if not ansible_name or not public_ip or not private_ip:
            continue

        if node_role == "control-plane":
            group = "controlplane"
        elif node_role == "worker":
            group = "workers"
        else:
            raise RuntimeError(f"unsupported node_role for {ansible_name}: {node_role}")
        groups[group]["hosts"].append(ansible_name)
        hostvars[ansible_name] = {
            "ansible_host": public_ip,
            "ansible_user": "root",
            "node_ip": private_ip,
            "ansible_python_interpreter": "/usr/bin/python3",
            "netbox_vm_id": vm["id"],
            "lifecycle_status": lifecycle,
        }
        if PRIVATE_KEY_FILE:
            hostvars[ansible_name]["ansible_ssh_private_key_file"] = PRIVATE_KEY_FILE

    inventory = {
        "_meta": {"hostvars": hostvars},
        **groups,
    }
    return inventory


def main():
    if len(sys.argv) > 1 and sys.argv[1] == "--host":
        print("{}")
        return
    print(json.dumps(build_inventory(), ensure_ascii=False))


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        raise SystemExit(1)
