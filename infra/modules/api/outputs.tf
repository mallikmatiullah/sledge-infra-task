output "api_id" {
  description = "HTTP API ID."
  value       = module.http_api.api_id
}

output "api_endpoint" {
  description = "Base URL of the API."
  value       = module.http_api.api_endpoint
}

output "stage_name" {
  description = "API stage name."
  value       = "$default"
}

output "function_name" {
  description = "Lambda function name."
  value       = module.lambda.lambda_function_name
}

output "function_arn" {
  description = "Lambda function ARN."
  value       = module.lambda.lambda_function_arn
}

output "app_role_arn" {
  description = "Lambda execution role ARN."
  value       = module.app_role.arn
}

output "app_secret_arn" {
  description = "ARN of the app secret (value is set out of band)."
  value       = module.app_secret.secret_arn
}
