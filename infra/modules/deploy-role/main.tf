# GitHub Actions OIDC identity provider. There can be only one per URL per
# account, so set create_oidc_provider = false if the account already has one.
module "github_oidc_provider" {
  source  = "terraform-aws-modules/iam/aws//modules/iam-oidc-provider"
  version = "6.12.0"

  create = var.create_oidc_provider
  url    = "https://token.actions.githubusercontent.com"

  tags = var.tags
}

# Role assumed by the CI deploy job through OIDC: no long-lived AWS keys in
# GitHub. It can only push new code to this one function. Infrastructure changes
# (terraform apply) are not done by CI.
module "deploy_role" {
  source  = "terraform-aws-modules/iam/aws//modules/iam-role"
  version = "6.12.0"

  name                 = "${var.name}-deploy"
  use_name_prefix      = false
  description          = "GitHub Actions deploy role for ${var.name} (code deploys only)"
  max_session_duration = 3600

  # Trust only this repo's protected GitHub environment, so other branches, forks
  # and pull requests can never assume the role.
  enable_github_oidc = true
  oidc_audiences     = ["sts.amazonaws.com"]
  oidc_subjects      = ["repo:${var.github_repository}:environment:${var.github_environment}"]

  create_inline_policy = true
  inline_policy_permissions = {
    DeployFunctionCode = {
      actions = [
        "lambda:UpdateFunctionCode",
        "lambda:GetFunction",              # `aws lambda wait function-updated-v2`
        "lambda:GetFunctionConfiguration", # `aws lambda wait function-updated`
      ]
      resources = [var.function_arn]
    }
  }

  tags = var.tags

  depends_on = [module.github_oidc_provider]
}
