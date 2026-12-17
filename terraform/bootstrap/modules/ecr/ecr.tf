# Creating ECR repo where the image is stored
resource "aws_ecr_repository" "ecr_repo" {
  #checkov:skip=CKV_AWS_136:Using default AES256 encryption to avoid monthly KMS CMK charges
  name                 = "ecs-project"
  image_tag_mutability = "IMMUTABLE"
  force_delete         = true

  image_scanning_configuration { # scans the image
    scan_on_push = true
  }
}

resource "aws_ecr_lifecycle_policy" "ecr_policy" {
  repository = aws_ecr_repository.ecr_repo.name

  policy = jsonencode({
    rules = [
      {
        rulePriority = 1
        description  = "Keep only the last 5 images"
        selection = {
          tagStatus   = "any"
          countType   = "imageCountMoreThan"
          countNumber = 5
        }
        action = {
          type = "expire"
        }
      }
    ]
  })
}
