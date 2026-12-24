variable "domain_name" {
  description = "Application hostname used by CloudFront"
  type        = string
}

variable "origin_domain_name" {
  description = "Origin hostname used by CloudFront to reach the ALB"
  type        = string
}

variable "tags" {
  description = "Common resource tags"
  type        = map(string)
  default     = {}
}
