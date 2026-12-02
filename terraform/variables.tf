variable "region" {
  type    = string
  default = "cn-hangzhou"
}

variable "cluster_name" {
  type = string
}

variable "availability_zone" {
  type = string
}

variable "image_id" {
  type = string
}

variable "ssh_cidr" {
  type = string
}

variable "ssh_public_key_path" {
  type    = string
  default = "~/.ssh/iac-course.pub"
}

variable "vpc_cidr" {
  type = string
}

variable "vswitch_cidr" {
  type = string
}
