locals {
  common_tags = {
    Project   = "iac-gitops-day4"
    ManagedBy = "terraform"
    Cluster   = var.cluster_name
  }
}

resource "alicloud_vpc" "cluster" {
  vpc_name   = "${var.cluster_name}-vpc"
  cidr_block = var.vpc_cidr
  tags       = local.common_tags
}

resource "alicloud_vswitch" "cluster" {
  vpc_id       = alicloud_vpc.cluster.id
  cidr_block   = var.vswitch_cidr
  zone_id      = var.availability_zone
  vswitch_name = "${var.cluster_name}-vswitch"
  tags         = local.common_tags
}

resource "alicloud_security_group" "cluster" {
  security_group_name = "${var.cluster_name}-sg"
  description         = "SSH from control host and internal cluster traffic"
  vpc_id              = alicloud_vpc.cluster.id
  tags                = local.common_tags
}

resource "alicloud_security_group_rule" "ssh" {
  type              = "ingress"
  ip_protocol       = "tcp"
  nic_type          = "intranet"
  policy            = "accept"
  port_range        = "22/22"
  priority          = 1
  security_group_id = alicloud_security_group.cluster.id
  cidr_ip           = var.ssh_cidr
}

resource "alicloud_security_group_rule" "vpc_internal" {
  type              = "ingress"
  ip_protocol       = "all"
  nic_type          = "intranet"
  policy            = "accept"
  port_range        = "-1/-1"
  priority          = 100
  security_group_id = alicloud_security_group.cluster.id
  cidr_ip           = var.vpc_cidr
}
