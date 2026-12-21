variable "name" {
  description = "Name of the API; used for the function, API, role and secret."
  type        = string
}

variable "files_bucket_name" {
  description = "Name of the private files bucket."
  type        = string
}

variable "files_bucket_arn" {
  description = "ARN of the private files bucket."
  type        = string
}

variable "initial_package_path" {
  description = "Path to the Lambda zip used when the function is first created (built by `npm run build`). Later code changes are deployed by CI."
  type        = string
}

variable "memory_size" {
  description = "Lambda memory in MB."
  type        = number
  default     = 512
}

variable "timeout_seconds" {
  description = "Lambda and integration timeout in seconds (API Gateway allows at most 30)."
  type        = number
  default     = 10

  validation {
    condition     = var.timeout_seconds > 0 && var.timeout_seconds <= 30
    error_message = "timeout_seconds must be between 1 and 30."
  }
}

variable "presigned_url_ttl_seconds" {
  description = "Lifetime of presigned URLs."
  type        = number
  default     = 300
}

variable "log_retention_days" {
  description = "CloudWatch log retention for function and access logs."
  type        = number
  default     = 30
}

variable "throttling_burst_limit" {
  description = "API Gateway stage burst limit."
  type        = number
  default     = 100
}

variable "throttling_rate_limit" {
  description = "API Gateway stage steady-state requests per second."
  type        = number
  default     = 50
}

variable "secret_recovery_window_in_days" {
  description = "Days a deleted secret can be recovered."
  type        = number
  default     = 7
}

variable "tags" {
  description = "Tags for all resources."
  type        = map(string)
  default     = {}
}
