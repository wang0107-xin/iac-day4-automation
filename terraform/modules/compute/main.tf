locals {
  common_tags = {
    Project   = "iac-gitops-day4"
    ManagedBy = "terraform"
    Cluster   = var.cluster_name
  }
}

resource "alicloud_ecs_key_pair" "cluster" {
  key_pair_name = "${var.cluster_name}-key"
  public_key    = file(pathexpand(var.ssh_public_key_path))
}

resource "alicloud_instance" "node" {
  for_each = var.node_specs

  availability_zone = var.availability_zone
  instance_name     = "${var.cluster_name}-${each.key}"
  host_name         = each.value.host_name
  image_id          = var.image_id
  instance_type     = each.value.instance_type

  vswitch_id      = var.vswitch_id
  security_groups = [var.security_group_id]
  key_name        = alicloud_ecs_key_pair.cluster.key_pair_name

  internet_charge_type       = "PayByTraffic"
  internet_max_bandwidth_out = 1

  system_disk_category = "cloud_essd"
  system_disk_size     = 40

  tags = merge(local.common_tags, {
    NodeRole = each.value.role
  })
}
