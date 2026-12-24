# =======================================================
# ROOT MODULE VARIABLES
# =======================================================

# -------------------------
# General / Region
# -------------------------
variable "region" {
  description = "AWS region for deployment"
  type        = string
  default     = "us-east-1"
}

variable "budget_account_id" {
  description = "Optional AWS account ID for Budgets."
  type        = string
  default     = null
  nullable    = true
}
# -------------------------
# ASG / Blue-Green Deployment
# -------------------------
variable "active_color" {
  description = "Which ASG should receive traffic: blue or green"
  type        = string
}

variable "required_capacity" {
  description = "Desired number of instances for the active ASG"
  type        = number
  default     = 2
}

variable "blue_capacity" {
  description = "Minimum and desired capacity for the blue ASG"
  type        = number

  validation {
    condition     = var.blue_capacity >= 0 && var.blue_capacity <= 2
    error_message = "Blue capacity must be between 0 and 2."
  }
}

variable "green_capacity" {
  description = "Minimum and desired capacity for the green ASG"
  type        = number

  validation {
    condition     = var.green_capacity >= 0 && var.green_capacity <= 2
    error_message = "Green capacity must be between 0 and 2."
  }
}

variable "deployment_color" {
  description = "Color of the environment being provisioned and health-checked"
  type        = string

  validation {
    condition     = contains(["blue", "green"], var.deployment_color)
    error_message = "Deployment color must be blue or green."
  }
}

variable "expected_healthy_targets" {
  description = "Number of healthy targets required before traffic switching"
  type        = number
  default     = 1
}

# -------------------------
# Domain
# -------------------------

variable "domain_name" {
  description = "Public application hostname served through CloudFront"
  type        = string
}

variable "origin_domain_name" {
  description = "Origin hostname used by CloudFront to connect to the ALB"
  type        = string
}

# -------------------------
# SSH / IAM
# -------------------------
variable "key" {
  description = "SSH key name for EC2 instances"
  type        = string
  sensitive   = true
}

variable "my_email" {
  description = "Email for monitoring/alerts"
  type        = string
  sensitive   = true
}

variable "alert_emails" {
  description = "List of emails for cost or SRE alerts"
  type        = list(string)
  sensitive   = false
}

# -------------------------
# Budget
# -------------------------
variable "budget_amount" {
  description = "Daily budget amount for cost monitoring"
  type        = number
  sensitive   = true
}

# -------------------------
# Bastion Section
# -------------------------
variable "bastion_ami" {
  description = "AMI ID for bastion host"
  type        = string
}

variable "bastion_instance_type" {
  description = "Instance type for bastion host"
  type        = string
  default     = "t3.micro"
}

variable "my_ip_cidr" {
  description = "Current public IP in CIDR format"
  type        = string
}

# -------------------------
# Database Section
# -------------------------
variable "db_name" {
  description = "Database name"
  type        = string
  default     = "pyfleet-db"
}

variable "db_username" {
  description = "Database username"
  type        = string
  default     = "pyfleet-db-user"
}

variable "db_password" {
  description = "Database password"
  type        = string
  sensitive   = true
}

# -------------------------
# Project Tags
# -------------------------
variable "project_name" {
  description = "Project tag applied to all resources"
  type        = string
  default     = "pyfleet"
}

variable "tags" {
  description = "Common tags applied to all resources"
  type        = map(string)
  default = {
    Project = "pyfleet"
    Owner   = "DevOps"
    Env     = "dev"
  }
}


variable "app_ami" {
  description = "AMI ID for app servers in ASG"
  type        = string
}

variable "instance_type" {
  description = "EC2 instance type for ASG"
  type        = string
  default     = "t2.micro"
}

variable "env" {
  description = "Environment tag value"
  type        = string
  default     = "dev"
}


variable "origin_header_name" {
  type    = string
  default = "x-pyfleet-origin-verify"
}

variable "cloudfront_origin_secret" {
  type      = string
  sensitive = true
}

variable "admin_ip_allowlist" {
  description = "IPv4 CIDR ranges allowed to access administrative paths"
  type        = list(string)
  default     = []
}
