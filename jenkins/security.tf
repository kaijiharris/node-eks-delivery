# One firewall for the Jenkins server.
#   in : the Jenkins port, from my IP (the web page) and from GitHub's webhook ranges (/github-webhook/)
#   out: everything (package installs, image pushes, AWS and Kubernetes API calls)
# No port 22: shell access goes through SSM Session Manager.
# GitHub's ranges are shared by every GitHub account, so each webhook also carries a secret that
# Jenkins checks before it starts a build.

resource "aws_security_group" "jenkins" {
  name        = "${var.project_name}-jenkins-sg"
  description = "Jenkins web page and GitHub webhook endpoint"
  vpc_id      = data.aws_vpc.app.id
}

resource "aws_vpc_security_group_ingress_rule" "jenkins_admin" {
  security_group_id = aws_security_group.jenkins.id
  description       = "Jenkins web page from my IP"
  cidr_ipv4         = var.admin_cidr
  ip_protocol       = "tcp"
  from_port         = var.jenkins_port
  to_port           = var.jenkins_port
}

resource "aws_vpc_security_group_ingress_rule" "jenkins_github_hooks" {
  for_each = toset(var.github_hook_cidrs)

  security_group_id = aws_security_group.jenkins.id
  description       = "GitHub webhook deliveries"
  cidr_ipv4         = each.value
  ip_protocol       = "tcp"
  from_port         = var.jenkins_port
  to_port           = var.jenkins_port
}

resource "aws_vpc_security_group_egress_rule" "jenkins_all" {
  security_group_id = aws_security_group.jenkins.id
  description       = "Package installs, image pushes, AWS and Kubernetes API calls"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

# Inside the VPC, the cluster's API name resolves to its PRIVATE endpoint, and that endpoint only
# accepts 443 from the cluster's own nodes. Without this rule, kubectl and helm on Jenkins time out.
resource "aws_vpc_security_group_ingress_rule" "cluster_api_from_jenkins" {
  security_group_id            = data.aws_eks_cluster.app.vpc_config[0].cluster_security_group_id
  description                  = "Kubernetes API from Jenkins (private endpoint)"
  referenced_security_group_id = aws_security_group.jenkins.id
  ip_protocol                  = "tcp"
  from_port                    = 443
  to_port                      = 443
}
