variable "cluster_name" {
  type = string
}

variable "availability_zone" {
  type = string
}

variable "image_id" {
  type = string
}

variable "vswitch_id" {
  type = string
}

variable "security_group_id" {
  type = string
}

variable "ssh_public_key_path" {
  type = string
}

variable "node_specs" {
  type = map(object({
    instance_type = string
    role          = string
    host_name     = string
  }))
}
