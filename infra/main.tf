module "network" {
  source = "../modules/network"

  name_prefix = "fleetops"
  vpc_cidr    = "10.0.0.0/16"

  public_subnets = {
    a = { cidr = "10.0.1.0/24", az = "eu-west-3a" }
    b = { cidr = "10.0.2.0/24", az = "eu-west-3b" }
  }

  private_subnets = {
    a = { cidr = "10.0.11.0/24", az = "eu-west-3a" }
    b = { cidr = "10.0.12.0/24", az = "eu-west-3b" }
  }
}

module "security" {
  source = "../modules/security"

  name_prefix = "fleetops"
  vpc_id      = module.network.vpc_id
  admin_cidr  = var.admin_cidr
}