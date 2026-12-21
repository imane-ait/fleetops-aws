output "endpoint" {
  description = "DB hostname (resolves to a private IP)"
  value       = aws_db_instance.main.address
}

output "port" {
  value = aws_db_instance.main.port
}

output "master_user_secret_arn" {
  description = "Secrets Manager ARN holding the generated master password"
  value       = aws_db_instance.main.master_user_secret[0].secret_arn
}