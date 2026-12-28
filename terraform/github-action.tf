# CI identity for GitHub Actions. No access keys: each workflow run gets a short-lived OIDC token from
# GitHub, and AWS trades it for temporary credentials of this role. Only runs on the gitops branch of
# this one repository can assume it, and they can only push images to the app's ECR repository.
# The role has no access to the cluster at all: deploying is Argo CD's job, from inside the cluster.

# The "sub" claim of this repository's OIDC tokens starts with repo:<owner>@<owner id>/<repo>@<repo id>.
# The IDs make it immutable: a renamed or re-created repository with the same name can't match.
variable "github_oidc_subject_prefix" {
  description = "repo:<owner>@<owner id>/<repo>@<repo id>, passed at apply time (TF_VAR_github_oidc_subject_prefix)"
  type        = string

  validation {
    condition     = startswith(var.github_oidc_subject_prefix, "repo:")
    error_message = "The github_oidc_subject_prefix value must start with \"repo:\"."
  }
}

variable "create_github_oidc_provider" {
  description = "An AWS account holds one GitHub OIDC provider. Set false to reuse one the account already has (aws iam list-open-id-connect-providers)."
  type        = bool
  default     = true
}

resource "aws_iam_openid_connect_provider" "github" {
  count          = var.create_github_oidc_provider ? 1 : 0
  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
}

data "aws_iam_openid_connect_provider" "github" {
  count = var.create_github_oidc_provider ? 0 : 1
  url   = "https://token.actions.githubusercontent.com"
}

locals {
  github_oidc_provider_arn = (
    var.create_github_oidc_provider
    ? aws_iam_openid_connect_provider.github[0].arn
    : data.aws_iam_openid_connect_provider.github[0].arn
  )
}

data "aws_iam_policy_document" "github_assume" {
  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [local.github_oidc_provider_arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values   = ["${var.github_oidc_subject_prefix}:ref:refs/heads/gitops"]
    }
  }
}

resource "aws_iam_role" "github_actions" {
  name               = "${var.project_name}-github-actions"
  assume_role_policy = data.aws_iam_policy_document.github_assume.json
}

data "aws_iam_policy_document" "github_push" {
  statement {
    sid       = "EcrLogin"
    actions   = ["ecr:GetAuthorizationToken"]
    resources = ["*"]
  }

  statement {
    sid = "EcrPush"
    actions = [
      "ecr:BatchCheckLayerAvailability",
      "ecr:InitiateLayerUpload",
      "ecr:UploadLayerPart",
      "ecr:CompleteLayerUpload",
      "ecr:PutImage",
      "ecr:BatchGetImage",
    ]
    resources = [aws_ecr_repository.app.arn]
  }
}

resource "aws_iam_role_policy" "github_push" {
  name   = "${var.project_name}-github-push"
  role   = aws_iam_role.github_actions.id
  policy = data.aws_iam_policy_document.github_push.json
}

output "github_actions_role_arn" {
  description = "Stored as the repository secret AWS_ROLE_ARN (it contains the account ID, so it's never committed or shown in logs)"
  value       = aws_iam_role.github_actions.arn
  sensitive   = true
}