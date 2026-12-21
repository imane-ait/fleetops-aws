variable "name_prefix" {
  description = "Prefix for all resource Name tags (e.g. fleetops)"
  type        = string
}

variable "vpc_cidr" {
  description = "CIDR block of the VPC"
  type        = string
}

variable "public_subnets" {
  description = "Public subnets, keyed by short name: { a = { cidr, az } }"
  type = map(object({
    cidr = string
    az   = string
  }))
}

variable "private_subnets" {
  description = "Private subnets, keyed by short name: { a = { cidr, az } }"
  type = map(object({
    cidr = string
    az   = string
  }))
}
