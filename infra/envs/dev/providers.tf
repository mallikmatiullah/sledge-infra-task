provider "aws" {
  region = var.region

  # Refuse to touch any account other than the one this environment targets.
  allowed_account_ids = [var.aws_account_id]

  # Only set for the offline plan (CI and the committed plan output): STS is
  # pointed at a local mock so `terraform plan` runs with no AWS account.
  # Leave it null for real plans and applies.
  endpoints {
    sts = var.sts_endpoint
  }

  default_tags {
    tags = {
      Project     = var.project
      Environment = var.environment
      ManagedBy   = "terraform"
      Repository  = var.github_repository
    }
  }
}
