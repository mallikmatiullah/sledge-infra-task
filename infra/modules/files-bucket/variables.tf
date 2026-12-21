variable "bucket_name" {
  description = "Globally unique bucket name."
  type        = string
}

variable "cors_allowed_origins" {
  description = "Origins allowed to use presigned URLs from a browser. Empty disables CORS."
  type        = list(string)
  default     = []
}

variable "noncurrent_version_expiration_days" {
  description = "Days to keep overwritten/deleted object versions."
  type        = number
  default     = 30
}

variable "tags" {
  description = "Tags for all resources."
  type        = map(string)
  default     = {}
}
