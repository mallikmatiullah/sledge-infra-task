output "api_endpoint" {
  description = "Base URL of the API."
  value       = module.api.api_endpoint
}

output "function_name" {
  description = "Lambda function name (set as AWS_LAMBDA_FUNCTION on the GitHub environment)."
  value       = module.api.function_name
}

output "deploy_role_arn" {
  description = "Deploy role ARN (set as AWS_DEPLOY_ROLE_ARN on the GitHub environment)."
  value       = module.deploy_role.role_arn
}

output "app_role_arn" {
  description = "Lambda execution role ARN."
  value       = module.api.app_role_arn
}

output "app_secret_arn" {
  description = "Secret to populate with `aws secretsmanager put-secret-value`."
  value       = module.api.app_secret_arn
}

output "files_bucket" {
  description = "Private files bucket."
  value       = module.files_bucket.bucket_name
}

output "alerts_topic_arn" {
  description = "SNS topic for alarms."
  value       = module.monitoring.alerts_topic_arn
}
