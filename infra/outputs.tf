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

output "ec2_public_ip" {
  value = module.compute.public_ip
}

output "ssh_command" {
  value = "ssh -i ~/.ssh/fleetops_ed25519 ubuntu@${module.compute.public_ip}"
}
output "db_endpoint" {
  value = module.database.endpoint
}

output "db_secret_arn" {
  value = module.database.master_user_secret_arn
}