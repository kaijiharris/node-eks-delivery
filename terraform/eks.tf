# The Kubernetes cluster, built with the community EKS module.

module "eks" {
  source  = "terraform-aws-modules/eks/aws"
  version = "~> 21.29"

  name               = local.cluster_name
  kubernetes_version = var.kubernetes_version

  vpc_id     = module.vpc.vpc_id
  subnet_ids = module.vpc.private_subnets

  # kubectl from this PC reaches the API over the internet; the nodes reach it privately.
  endpoint_public_access = true

  # Gives the IAM identity that runs "terraform apply" cluster-admin, so kubectl works right away.
  enable_cluster_creator_admin_permissions = true

  # Pods get AWS roles through EKS Pod Identity (addon-roles.tf), so the older IRSA OIDC provider isn't needed.
  enable_irsa = false

  addons = {
    coredns    = {}
    kube-proxy = {}
    eks-pod-identity-agent = {
      before_compute = true
    }
    vpc-cni = {
      before_compute = true
      configuration_values = jsonencode({
        env = {
          # A t3.small can run only 11 pods with plain IPs; prefix delegation raises that to 110,
          # so the system pods, the cluster helpers and the app's scaled-out pods all fit.
          ENABLE_PREFIX_DELEGATION = "true"
          WARM_PREFIX_TARGET       = "1"
        }
      })
    }
    # The HPA needs CPU and memory numbers from somewhere; metrics-server provides them.
    metrics-server = {}
  }

  eks_managed_node_groups = {
    default = {
      ami_type       = "AL2023_x86_64_STANDARD" # Amazon Linux 2 node images are no longer published
      instance_types = [var.node_instance_type]

      min_size     = var.node_min
      max_size     = var.node_max
      desired_size = var.node_min
    }
  }
}
