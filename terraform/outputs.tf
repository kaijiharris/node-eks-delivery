# Printed after apply. Outputs that contain the account ID are marked sensitive, so the screen shows
# (sensitive value); "terraform output -raw <name>" still hands them to the next command.

output "cluster_name" {
  value = module.eks.cluster_name
}

output "configure_kubectl" {
  description = "Run this once after apply so kubectl talks to the new cluster"
  value       = "aws eks update-kubeconfig --region ${var.aws_region} --name ${module.eks.cluster_name} --alias ${module.eks.cluster_name}"
}

output "vpc_id" {
  description = "The load balancer controller needs it at install time"
  value       = module.vpc.vpc_id
}

output "ecr_repository_url" {
  description = "Push the app image here (contains the account ID)"
  value       = aws_ecr_repository.app.repository_url
  sensitive   = true
}
