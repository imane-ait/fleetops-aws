variable "name_prefix" {
  description = "Prefix for Name tags (e.g. fleetops)"
  type        = string
}

variable "subnet_id" {
  description = "Public subnet in which the instance is launched"
  type        = string
}

variable "security_group_ids" {
  description = "Security groups attached to the instance"
  type        = list(string)
}

variable "public_key" {
  description = "SSH public key (OpenSSH format) authorised for the ubuntu user"
  type        = string
}

variable "instance_type" {
  description = "EC2 size. t3.small = 2 GiB RAM, the minimum for k3s"
  type        = string
  default     = "t3.small"
}