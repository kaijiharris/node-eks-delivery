# The image registry. Each build pushes one image, tagged <build>-<commit>, for example 42-1cbd8c2.

resource "aws_ecr_repository" "app" {
  name = "${var.project_name}-hello-world"

  # A tag can never be overwritten, so a tag always means one exact image.
  # Deploys therefore use that tag, never "latest".
  image_tag_mutability = "IMMUTABLE"

  # Lets "terraform destroy" remove the repository even while it still holds images.
  force_delete = true

  # ECR checks every pushed image against known vulnerabilities.
  image_scanning_configuration {
    scan_on_push = true
  }
}

# Keep the 10 newest images; older ones are deleted automatically.
resource "aws_ecr_lifecycle_policy" "app" {
  repository = aws_ecr_repository.app.name

  policy = jsonencode({
    rules = [{
      rulePriority = 1
      description  = "Keep the last 10 images"
      selection = {
        tagStatus   = "any"
        countType   = "imageCountMoreThan"
        countNumber = 10
      }
      action = { type = "expire" }
    }]
  })
}
