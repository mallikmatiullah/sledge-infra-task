variable "name" {
  description = "Name prefix."
  type        = string
}

variable "aws_account_id" {
  description = "Account ID; only CloudWatch in this account may publish alerts."
  type        = string
}

variable "api_id" {
  description = "API Gateway HTTP API ID."
  type        = string
}

variable "stage_name" {
  description = "API Gateway stage name."
  type        = string
  default     = "$default"
}

variable "error_threshold" {
  description = "5xx responses per minute that count as a breaching datapoint."
  type        = number
  default     = 1
}

variable "evaluation_periods" {
  description = "Minutes evaluated."
  type        = number
  default     = 5
}

variable "datapoints_to_alarm" {
  description = "Breaching minutes (out of evaluation_periods) needed to alarm."
  type        = number
  default     = 2
}

variable "alarm_emails" {
  description = "Email addresses subscribed to alerts (each must confirm the subscription)."
  type        = list(string)
  default     = []
}

variable "tags" {
  description = "Tags for all resources."
  type        = map(string)
  default     = {}
}
