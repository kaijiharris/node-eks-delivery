# A separate Terraform stack for the Jenkins server, with its own state. It can be rebuilt or
# destroyed without touching the cluster in ../terraform, which it only reads.
terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.59"
    }
  }
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project   = var.project_name
      Component = "jenkins"
      ManagedBy = "terraform"
    }
  }
}
