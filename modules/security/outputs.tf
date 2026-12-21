output "sg_app_id" {
  description = "Security group of the EC2 app host"
  value       = aws_security_group.app.id
}

output "sg_db_id" {
  description = "Security group of the RDS database"
  value       = aws_security_group.db.id
}