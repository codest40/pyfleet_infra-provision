# =======================================================
# WAF MODULE VARIABLES - PYFLEET
# =======================================================

variable "name" {
  type        = string
  description = "WAF Web ACL name"
}

variable "scope" {
  type        = string
  description = "WAF scope: REGIONAL or CLOUDFRONT"
}

variable "login_rate_limit" {
  type        = number
  description = "Rate limit for /login"
  default     = 50
}

variable "api_rate_limit" {
  type        = number
  description = "Rate limit for API endpoints"
  default     = 500
}

variable "admin_ip_allowlist" {
  type        = list(string)
  description = "List of admin IPs allowed"
  default     = []
}

variable "blocked_countries" {
  type        = list(string)
  description = "List of countries to block"
  default     = []
}

variable "enable_logging" {
  type        = bool
  description = "Enable WAF logging to CloudWatch"
  default     = true
}

variable "admin_paths" {
  type        = list(string)
  description = "Administrative URI path prefixes restricted to trusted IP addresses"
  default     = []
}


variable "enable_rate_limiting" {
  type        = bool
  description = "Enable login and API rate limiting"
  default     = true
}

variable "enable_origin_header_validation" {
  type        = bool
  description = "Enable CloudFront origin-header validation on the regional WAF"
  default     = false
}

variable "origin_header_name" {
  type        = string
  description = "Custom header name sent by CloudFront to the ALB"
  default     = ""
}

variable "origin_header_value" {
  type        = string
  description = "Secret custom header value used to verify CloudFront origin requests"
  default     = ""
  sensitive   = true
}

variable "tags" {
  type        = map(string)
  description = "Tags for all WAF resources"
  default     = {}
}
