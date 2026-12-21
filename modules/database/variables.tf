variable "name_prefix" {
  description = "Prefix for identifiers and Name tags (e.g. fleetops)"
  type        = string
}

variable "private_subnet_ids" {
  description = "Private subnets for the DB subnet group (at least 2 AZs)"
  type        = list(string)
}

variable "security_group_ids" {
  description = "Security groups attached to the DB"
  type        = list(string)
}

variable "engine_version" {
  description = "PostgreSQL major version"
  type        = string
  default     = "16"
}

variable "instance_class" {
  description = "RDS instance size"
  type        = string
  default     = "db.t4g.micro"
}

variable "db_name" {
  description = "Initial database name"
  type        = string
  default     = "fleetops"
}

variable "username" {
  description = "Master username (the password is generated and stored by AWS)"
  type        = string
  default     = "fleetops_admin"
}