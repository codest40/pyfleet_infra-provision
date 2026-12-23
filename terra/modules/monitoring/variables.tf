# =========================
# GLOBAL CONTEXT
# =========================

variable "project_name" {
  description = "Project name for alarm naming and tagging"
  type        = string
  default     = "pyfleet"
}

variable "environment" {
  description = "Environment name (dev/staging/prod)"
  type        = string
}

variable "region" {
  description = "AWS region where monitored resources are deployed"
  type        = string
}

variable "tags" {
  description = "Common tags applied to all monitoring resources"
  type        = map(string)
}


# =========================
# ALB INPUTS
# =========================

variable "alb_name" {
  description = "Full CloudWatch dimension value of the Application Load Balancer"
  type        = string
}


# =========================
# TARGET GROUP INPUTS
# =========================

variable "target_groups" {
  description = "Target groups to monitor, keyed by deployment color"
  type = map(object({
    arn  = string
    name = string
  }))
}


# =========================
# ASG INPUTS
# =========================

variable "asg_name" {
  description = "Name of the currently active Auto Scaling Group"
  type        = string
}


# =========================
# ALERTING
# =========================

variable "enable_alerts" {
  description = "Whether to enable CloudWatch alarms"
  type        = bool
  default     = true
}

variable "alert_email" {
  description = "Email address to receive application monitoring alerts"
  type        = string
}

variable "alb_5xx_threshold" {
  description = "Number of ALB-generated 5XX errors that triggers an alarm per evaluation period"
  type        = number
  default     = 5
}

variable "unhealthy_host_threshold" {
  description = "Average unhealthy target count that triggers an alarm"
  type        = number
  default     = 1
}


# =========================
# DASHBOARD
# =========================

variable "dashboard_name" {
  description = "Name of the CloudWatch service dashboard"
  type        = string
}
