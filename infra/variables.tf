variable "admin_cidr" {
  description = "Only source allowed to SSH into the EC2 (VPS public IP, /32)"
  type        = string

  validation {
    condition     = can(cidrhost(var.admin_cidr, 0)) && endswith(var.admin_cidr, "/32")
    error_message = "admin_cidr must be a single IP in CIDR form, e.g. 203.0.113.10/32."
  }
}

variable "ssh_public_key" {
  description = "SSH public key (OpenSSH format) for the EC2 ubuntu user"
  type        = string

  validation {
    condition     = startswith(var.ssh_public_key, "ssh-ed25519 ")
    error_message = "ssh_public_key must be an ed25519 public key (starts with 'ssh-ed25519 ')."
  }
}