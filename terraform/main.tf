module "network" {
  source = "./modules/network"

  cluster_name      = var.cluster_name
  vpc_cidr          = var.vpc_cidr
  vswitch_cidr      = var.vswitch_cidr
  availability_zone = var.availability_zone
  ssh_cidr          = var.ssh_cidr
}

module "compute" {
  source = "./modules/compute"

  cluster_name        = var.cluster_name
  availability_zone   = var.availability_zone
  image_id            = var.image_id
  vswitch_id          = module.network.vswitch_id
  security_group_id   = module.network.security_group_id
  ssh_public_key_path = var.ssh_public_key_path

  node_specs = {
    controlplane = {
      instance_type = "ecs.e-c1m2.large"
      role          = "control-plane"
      host_name     = "controlplane"
    }
    worker = {
      instance_type = "ecs.e-c1m2.large"
      role          = "worker"
      host_name     = "worker"
    }
  }
}
