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

module "compute" {
  source = "../modules/compute"

  name_prefix        = "fleetops"
  subnet_id          = module.network.public_subnet_ids["a"]
  security_group_ids = [module.security.sg_app_id]
  public_key         = var.ssh_public_key
}

module "database" {
  source = "../modules/database"

  name_prefix        = "fleetops"
  private_subnet_ids = values(module.network.private_subnet_ids)
  security_group_ids = [module.security.sg_db_id]
}