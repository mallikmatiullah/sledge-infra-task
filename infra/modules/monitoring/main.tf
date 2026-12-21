module "alerts_topic" {
  source  = "terraform-aws-modules/sns/aws"
  version = "7.2.0"

  name              = "${var.name}-alerts"
  kms_master_key_id = "alias/aws/sns"

  # Only CloudWatch alarms in this account may publish to the topic.
  create_topic_policy         = true
  enable_default_topic_policy = false
  topic_policy_statements = {
    cloudwatch = {
      sid     = "AllowCloudWatchAlarms"
      actions = ["sns:Publish"]
      principals = [{
        type        = "Service"
        identifiers = ["cloudwatch.amazonaws.com"]
      }]
      condition = [{
        test     = "StringEquals"
        variable = "aws:SourceAccount"
        values   = [var.aws_account_id]
      }]
    }
  }

  subscriptions = {
    for i, email in var.alarm_emails : "email-${i}" => {
      protocol = "email"
      endpoint = email
    }
  }

  tags = var.tags
}

# Fires when the API returns any 5xx responses in N of M one-minute periods.
# HTTP API metrics: namespace AWS/ApiGateway, metric "5xx", dimensions ApiId + Stage.
module "api_5xx_alarm" {
  source  = "terraform-aws-modules/cloudwatch/aws//modules/metric-alarm"
  version = "6.0.0"

  alarm_name        = "${var.name}-api-5xx"
  alarm_description = "API Gateway ${var.api_id} returned 5xx errors (>= ${var.error_threshold} per minute in ${var.datapoints_to_alarm} of ${var.evaluation_periods} minutes)."

  namespace   = "AWS/ApiGateway"
  metric_name = "5xx"
  dimensions = {
    ApiId = var.api_id
    Stage = var.stage_name
  }

  statistic           = "Sum"
  period              = 60
  evaluation_periods  = var.evaluation_periods
  datapoints_to_alarm = var.datapoints_to_alarm
  threshold           = var.error_threshold
  comparison_operator = "GreaterThanOrEqualToThreshold"
  treat_missing_data  = "notBreaching" # no traffic = no errors

  alarm_actions = [module.alerts_topic.topic_arn]
  ok_actions    = [module.alerts_topic.topic_arn]

  tags = var.tags
}
