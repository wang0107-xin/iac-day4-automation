output "vpc_id" {
  value = module.network.vpc_id
}

output "vswitch_id" {
  value = module.network.vswitch_id
}

output "security_group_id" {
  value = module.network.security_group_id
}

output "node_public_ips" {
  value = module.compute.node_public_ips
}

output "node_private_ips" {
  value = module.compute.node_private_ips
}

output "node_instance_ids" {
  value = module.compute.node_instance_ids
}
output "region" {
  value = var.region
}

output "cluster_name" {
  value = var.cluster_name
}

output "nodes" {
  value = {
    for node_name in keys(module.compute.node_instance_ids) : node_name => {
      ansible_name = node_name
      instance_id  = module.compute.node_instance_ids[node_name]
      public_ip    = module.compute.node_public_ips[node_name]
      private_ip   = module.compute.node_private_ips[node_name]
      node_role    = module.compute.node_roles[node_name]
    }
  }
}
