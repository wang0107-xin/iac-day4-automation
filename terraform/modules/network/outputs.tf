output "vpc_id" {
  value = alicloud_vpc.cluster.id
}

output "vswitch_id" {
  value = alicloud_vswitch.cluster.id
}

output "security_group_id" {
  value = alicloud_security_group.cluster.id
}
