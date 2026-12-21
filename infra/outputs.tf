output "vpc_id" {
  value = module.network.vpc_id
}

output "public_subnet_ids" {
  value = module.network.public_subnet_ids
}

output "private_subnet_ids" {
  value = module.network.private_subnet_ids
}

output "sg_app_id" {
  value = module.security.sg_app_id
}

output "sg_db_id" {
  value = module.security.sg_db_id
}