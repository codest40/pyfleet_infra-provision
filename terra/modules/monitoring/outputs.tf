# =========================
# TARGET GROUP ALARM OUTPUTS
# =========================

output "target_group_alarm_names" {
  description = "Names of target group unhealthy-host alarms"
  value       = [for alarm in values(aws_cloudwatch_metric_alarm.tg_unhealthy_hosts) : alarm.alarm_name]
}


# =========================
# ALB ALARM OUTPUTS
# =========================

output "alb_alarm_names" {
  description = "Names of ALB-related alarms"

  value = concat(
    aws_cloudwatch_metric_alarm.alb_5xx_errors[*].alarm_name,
    aws_cloudwatch_metric_alarm.alb_latency_p95[*].alarm_name
  )
}


# =========================
# ASG ALARM OUTPUT
# =========================

output "asg_alarm_name" {
  description = "Name of the ASG capacity alarm"
  value       = try(aws_cloudwatch_metric_alarm.asg_insufficient_capacity[0].alarm_name, null)
}


# =========================
# SNS OUTPUTS
# =========================

output "sns_topic_arn" {
  description = "SNS topic ARN for application monitoring alerts"
  value       = aws_sns_topic.alerts.arn
}

output "alert_email" {
  description = "Email address subscribed to application monitoring alerts"
  value       = var.alert_email
}


# =========================
# DASHBOARD OUTPUT
# =========================

output "dashboard_name" {
  description = "CloudWatch dashboard name"
  value       = aws_cloudwatch_dashboard.service_dashboard.dashboard_name
}
