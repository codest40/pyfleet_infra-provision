output "regional_cert_arn" {
  description = "Issued regional ACM certificate ARN for ALB"
  value       = aws_acm_certificate_validation.regional_cert.certificate_arn
}

output "cloudfront_cert_arn" {
  description = "Issued us-east-1 ACM certificate ARN for CloudFront"
  value       = aws_acm_certificate_validation.cf_cert.certificate_arn
}

output "hosted_zone_id" {
  description = "Route 53 hosted zone ID for Pyfleet"
  value       = aws_route53_zone.main.zone_id
}
