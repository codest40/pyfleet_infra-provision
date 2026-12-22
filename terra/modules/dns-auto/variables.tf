variable "route53_zone_id" {
  description = "Route 53 hosted zone ID for the application domain"
  type        = string
}

variable "domain_name" {
  description = "Application hostname pointing to CloudFront"
  type        = string
}

variable "origin_domain_name" {
  description = "Origin hostname pointing to ALB"
  type        = string
}

variable "cloudfront_domain" {
  description = "CloudFront distribution domain name"
  type        = string
}

variable "cloudfront_zone" {
  description = "CloudFront distribution hosted-zone ID"
  type        = string
}

variable "alb_dns_name" {
  description = "ALB DNS name"
  type        = string
}

variable "alb_zone_id" {
  description = "ALB canonical hosted-zone ID"
  type        = string
}