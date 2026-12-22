output "regional_cert_arn" {
  description = "Issued regional ACM certificate ARN for ALB"
  value       = aws_acm_certificate_validation.regional_cert.certificate_arn
}

output "cloudfront_cert_arn" {
  description = "Issued us-east-1 ACM certificate ARN for CloudFront"
  value       = aws_acm_certificate_validation.cf_cert.certificate_arn
}