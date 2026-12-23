# The network, built with the community VPC module.
#   public subnets : the internet-facing load balancer and the NAT gateway
#   private subnets: the worker nodes (no public IPs)
# One NAT gateway, not one per zone, halves the NAT cost. It's a single point of failure: if its zone
# goes down, the nodes in the other zone lose internet access. Production runs one per zone.

data "aws_availability_zones" "available" {
  state = "available"

  # Skip zones that are not standard AWS regions (Local Zones, Wavelength).
  filter {
    name   = "opt-in-status"
    values = ["opt-in-not-required"]
  }
}

locals {
  cluster_name = "${var.project_name}-eks"
  azs          = slice(data.aws_availability_zones.available.names, 0, 2)
}

module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "~> 6.7"

  name = "${var.project_name}-vpc"
  cidr = var.vpc_cidr
  azs  = local.azs

  # /20 private subnets leave room for many pod IPs; /24 public subnets are plenty for the ALB and NAT.
  private_subnets = [for i in range(2) : cidrsubnet(var.vpc_cidr, 4, i)]
  public_subnets  = [for i in range(2) : cidrsubnet(var.vpc_cidr, 8, 48 + i)]

  enable_nat_gateway = true
  single_nat_gateway = true

  # These tags tell the AWS Load Balancer Controller where it may put load balancers.
  public_subnet_tags = {
    "kubernetes.io/role/elb" = 1
  }
  private_subnet_tags = {
    "kubernetes.io/role/internal-elb" = 1
  }
}
