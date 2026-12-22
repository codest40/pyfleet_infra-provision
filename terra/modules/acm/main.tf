# =======================================================
# ACM CERTIFICATES
# =======================================================

# -------------------------------------------------------
# REGIONAL CERTIFICATE FOR ALB
# -------------------------------------------------------

resource "aws_acm_certificate" "regional_cert" {
  domain_name       = var.origin_domain_name
  validation_method = "DNS"

  tags = merge(var.tags, {
    Name = "alb-cert"
  })

  lifecycle {
    create_before_destroy = true
  }
}

# -------------------------------------------------------
# CLOUDFRONT CERTIFICATE
# -------------------------------------------------------

resource "aws_acm_certificate" "cf_cert" {
  provider          = aws.us_east_1
  domain_name       = var.domain_name
  validation_method = "DNS"

  tags = merge(var.tags, {
    Name = "cloudfront-cert"
  })

  lifecycle {
    create_before_destroy = true
  }
}

# -------------------------------------------------------
# DNS VALIDATION RECORDS
# -------------------------------------------------------

locals {
  validation_options = merge(
    {
      for dvo in aws_acm_certificate.regional_cert.domain_validation_options :
      dvo.resource_record_name => {
        name  = dvo.resource_record_name
        type  = dvo.resource_record_type
        value = dvo.resource_record_value
      }
    },
    {
      for dvo in aws_acm_certificate.cf_cert.domain_validation_options :
      dvo.resource_record_name => {
        name  = dvo.resource_record_name
        type  = dvo.resource_record_type
        value = dvo.resource_record_value
      }
    }
  )
}

resource "aws_route53_record" "validation" {
  for_each = local.validation_options

  zone_id = var.route53_zone_id
  name    = each.value.name
  type    = each.value.type
  ttl     = 60

  records = [each.value.value]

  allow_overwrite = true
}

# -------------------------------------------------------
# REGIONAL CERTIFICATE VALIDATION
# -------------------------------------------------------

resource "aws_acm_certificate_validation" "regional_cert" {
  certificate_arn = aws_acm_certificate.regional_cert.arn

  validation_record_fqdns = distinct([
    for dvo in aws_acm_certificate.regional_cert.domain_validation_options :
    aws_route53_record.validation[dvo.resource_record_name].fqdn
  ])
}

# -------------------------------------------------------
# CLOUDFRONT CERTIFICATE VALIDATION
# -------------------------------------------------------

resource "aws_acm_certificate_validation" "cf_cert" {
  provider        = aws.us_east_1
  certificate_arn = aws_acm_certificate.cf_cert.arn

  validation_record_fqdns = distinct([
    for dvo in aws_acm_certificate.cf_cert.domain_validation_options :
    aws_route53_record.validation[dvo.resource_record_name].fqdn
  ])
}