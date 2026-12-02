output "node_public_ips" {
  value = {
    for name, instance in alicloud_instance.node : name => instance.public_ip
  }
}

output "node_private_ips" {
  value = {
    for name, instance in alicloud_instance.node : name => instance.private_ip
  }
}

output "node_instance_ids" {
  value = {
    for name, instance in alicloud_instance.node : name => instance.id
  }
}
output "node_roles" {
  value = {
    for name, spec in var.node_specs : name => spec.role
  }
}
