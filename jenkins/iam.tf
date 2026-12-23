# What the Jenkins server may do in AWS. No access keys: the role is attached to the instance, and
# the AWS CLI, docker login and kubectl all pick it up automatically.

data "aws_iam_policy_document" "ec2_assume" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "jenkins" {
  name               = "${var.project_name}-jenkins"
  assume_role_policy = data.aws_iam_policy_document.ec2_assume.json
}

# SSM gives a shell (and one-off commands) without SSH, so there is no port 22 and no key pair.
resource "aws_iam_role_policy_attachment" "ssm" {
  role       = aws_iam_role.jenkins.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

data "aws_iam_policy_document" "jenkins_deploy" {
  # 1. Log docker in to ECR. AWS only allows this call on "*".
  statement {
    sid       = "EcrLogin"
    actions   = ["ecr:GetAuthorizationToken"]
    resources = ["*"]
  }

  # 2. Push images to, and read them from, this project's one repository.
  statement {
    sid = "EcrPushPull"
    actions = [
      "ecr:BatchCheckLayerAvailability",
      "ecr:BatchGetImage",
      "ecr:GetDownloadUrlForLayer",
      "ecr:InitiateLayerUpload",
      "ecr:UploadLayerPart",
      "ecr:CompleteLayerUpload",
      "ecr:PutImage",
      "ecr:DescribeImages",
    ]
    resources = [data.aws_ecr_repository.app.arn]
  }

  # 3. Build a kubeconfig for this one cluster. What kubectl may then do inside the cluster is
  #    decided by the access entry in eks-access.tf, not by IAM.
  statement {
    sid       = "EksDescribe"
    actions   = ["eks:DescribeCluster"]
    resources = [data.aws_eks_cluster.app.arn]
  }
}

resource "aws_iam_role_policy" "jenkins_deploy" {
  name   = "${var.project_name}-jenkins-deploy"
  role   = aws_iam_role.jenkins.id
  policy = data.aws_iam_policy_document.jenkins_deploy.json
}

resource "aws_iam_instance_profile" "jenkins" {
  name = "${var.project_name}-jenkins"
  role = aws_iam_role.jenkins.name
}
