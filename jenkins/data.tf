# Read-only lookups of what ../terraform built, by tag or name. No IDs are hardcoded.

data "aws_vpc" "app" {
  filter {
    name   = "tag:Name"
    values = ["${var.project_name}-vpc"]
  }
}

data "aws_subnet" "public" {
  vpc_id = data.aws_vpc.app.id

  filter {
    name   = "tag:Name"
    values = ["${var.project_name}-vpc-public-${var.aws_region}a"]
  }
}

data "aws_eks_cluster" "app" {
  name = "${var.project_name}-eks"
}

data "aws_ecr_repository" "app" {
  name = "${var.project_name}-hello-world"
}

# Newest Amazon Linux 2023 image, published by AWS in a public SSM parameter.
data "aws_ssm_parameter" "al2023_ami" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}
