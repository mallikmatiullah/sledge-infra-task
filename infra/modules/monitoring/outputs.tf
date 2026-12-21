output "alerts_topic_arn" {
  description = "SNS topic receiving alarm notifications."
  value       = module.alerts_topic.topic_arn
}

output "api_5xx_alarm_arn" {
  description = "ARN of the API 5xx alarm."
  value       = module.api_5xx_alarm.cloudwatch_metric_alarm_arn
}
