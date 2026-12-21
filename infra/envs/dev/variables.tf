variable "aws_account_id" {
  description = "AWS account this environment is deployed to. The provider refuses any other account."
  type        = string

  validation {
    condition     = can(regex("^[0-9]{12}$", var.aws_account_id))
    error_message = "aws_account_id must be 12 digits."
  }
}

variable "region" {
  description = "AWS region."
  type        = string
}

variable "project" {
  description = "Project name, used in resource names."
  type        = string
  default     = "sledge"
}

variable "environment" {
  description = "Environment name, used in resource names."
  type        = string
  default     = "dev"
}

variable "github_repository" {
  description = "GitHub repository (owner/name) whose deploy job may assume the deploy role."
  type        = string
}

variable "github_environment" {
  description = "GitHub Actions environment used by the deploy job."
  type        = string
  default     = "production"
}

variable "create_github_oidc_provider" {
  description = "Create the GitHub OIDC provider. Set false if the account already has one."
  type        = bool
  default     = true
}

variable "initial_package_path" {
  description = "Lambda zip used when the function is first created."
  type        = string
  default     = "../../../app/lambda.zip"
}

variable "cors_allowed_origins" {
  description = "Browser origins allowed to use presigned URLs."
  type        = list(string)
  default     = []
}

variable "alarm_emails" {
  description = "Emails subscribed to the alerts topic."
  type        = list(string)
  default     = []
}

variable "sts_endpoint" {
  description = "Offline plan only: STS endpoint of a local mock. Leave null for real use."
  type        = string
  default     = null
}
