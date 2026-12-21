output "instance_id" {
  value = aws_instance.app.id
}

output "public_ip" {
  description = "Public IP of the app host (SSH, Ansible)"
  value       = aws_instance.app.public_ip
}