# Printed after apply.

output "jenkins_url" {
  description = "Open in a browser once first boot finishes (about 4 minutes)"
  value       = "http://${aws_eip.jenkins.public_ip}:${var.jenkins_port}"
}

output "github_webhook_url" {
  description = "GitHub repository: Settings, Webhooks, Payload URL"
  value       = "http://${aws_eip.jenkins.public_ip}:${var.jenkins_port}/github-webhook/"
}

output "instance_id" {
  description = "For SSM: one-off commands or a shell, without SSH"
  value       = aws_instance.jenkins.id
}
