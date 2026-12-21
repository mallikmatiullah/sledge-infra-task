output "role_arn" {
  description = "Deploy role ARN; set it as the AWS_DEPLOY_ROLE_ARN variable on the GitHub environment."
  value       = module.deploy_role.arn
}
