# Lets the Jenkins role into the cluster, but only to edit objects in the app's namespace.
# It cannot touch kube-system, other namespaces, nodes or cluster-wide settings, and it can't create
# the namespace either: the first deploy, done by hand, creates it.

resource "aws_eks_access_entry" "jenkins" {
  cluster_name  = data.aws_eks_cluster.app.name
  principal_arn = aws_iam_role.jenkins.arn
  type          = "STANDARD"
}

resource "aws_eks_access_policy_association" "jenkins_edit_app_namespace" {
  cluster_name  = data.aws_eks_cluster.app.name
  principal_arn = aws_eks_access_entry.jenkins.principal_arn
  policy_arn    = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSEditPolicy"

  access_scope {
    type       = "namespace"
    namespaces = [var.app_namespace]
  }
}
