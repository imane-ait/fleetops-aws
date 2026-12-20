variable "admin_cidr" {
  description = "Only source allowed to SSH into the EC2 (VPS public IP, /32)"
  type        = string

  validation {
    condition     = can(cidrhost(var.admin_cidr, 0)) && endswith(var.admin_cidr, "/32")
    error_message = "admin_cidr must be a single IP in CIDR form, e.g. 203.0.113.10/32."
  }
}