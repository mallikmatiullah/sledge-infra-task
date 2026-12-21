data "aws_caller_identity" "current" {}

locals {
  name = "${var.project}-${var.environment}"
  tags = {
    Project     = var.project
    Environment = var.environment
  }
}

module "files_bucket" {
  source = "../../modules/files-bucket"

  # Account ID + region suffix keeps the global bucket name unique.
  bucket_name          = "${local.name}-files-${data.aws_caller_identity.current.account_id}-${var.region}"
  cors_allowed_origins = var.cors_allowed_origins

  tags = local.tags
}

module "api" {
  source = "../../modules/api"

  name                 = "${local.name}-api"
  files_bucket_name    = module.files_bucket.bucket_name
  files_bucket_arn     = module.files_bucket.bucket_arn
  initial_package_path = var.initial_package_path

  tags = local.tags
}

module "deploy_role" {
  source = "../../modules/deploy-role"

  name                 = local.name
  github_repository    = var.github_repository
  github_environment   = var.github_environment
  function_arn         = module.api.function_arn
  create_oidc_provider = var.create_github_oidc_provider

  tags = local.tags
}

module "monitoring" {
  source = "../../modules/monitoring"

  name           = local.name
  aws_account_id = data.aws_caller_identity.current.account_id
  api_id         = module.api.api_id
  stage_name     = module.api.stage_name
  alarm_emails   = var.alarm_emails

  tags = local.tags
}
