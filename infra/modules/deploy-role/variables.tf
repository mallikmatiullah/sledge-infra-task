variable "name" {
  description = "Name prefix."
  type        = string
}

variable "github_repository" {
  description = "GitHub repository allowed to assume the role, as owner/name."
  type        = string

  validation {
    condition     = can(regex("^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$", var.github_repository))
    error_message = "github_repository must look like owner/name."
  }
}

variable "github_environment" {
  description = "GitHub Actions environment the deploy job runs in."
  type        = string
  default     = "production"
}

variable "function_arn" {
  description = "ARN of the Lambda function the pipeline may deploy to."
  type        = string
}

variable "create_oidc_provider" {
  description = "Create the GitHub OIDC provider (only one can exist per account)."
  type        = bool
  default     = true
}

variable "tags" {
  description = "Tags for all resources."
  type        = map(string)
  default     = {}
}
