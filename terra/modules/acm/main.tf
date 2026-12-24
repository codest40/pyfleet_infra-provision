# =======================================================
# ACM CERTIFICATES - PYFLEET
# =======================================================

# -------------------------------------------------------
# ROUTE 53 HOSTED ZONE
# -------------------------------------------------------

resource "aws_route53_zone" "main" {
  name = var.domain_name

  comment = "Pyfleet DNS hosted zone"

  tags = merge(var.tags, {
    Name = "pyfleet-hosted-zone"
  })
}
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
  # Each certificate currently has one domain and therefore
  # one DNS validation option.
  #
  # Static keys allow Terraform to determine resource
  # instances during planning. ACM supplies the values at apply.

  validation_options = {
    regional = {
      name = tolist(
        aws_acm_certificate.regional_cert.domain_validation_options
      )[0].resource_record_name

      type = tolist(
        aws_acm_certificate.regional_cert.domain_validation_options
      )[0].resource_record_type

      value = tolist(
        aws_acm_certificate.regional_cert.domain_validation_options
      )[0].resource_record_value
    }

    cloudfront = {
      name = tolist(
        aws_acm_certificate.cf_cert.domain_validation_options
      )[0].resource_record_name

      type = tolist(
        aws_acm_certificate.cf_cert.domain_validation_options
      )[0].resource_record_type

      value = tolist(
        aws_acm_certificate.cf_cert.domain_validation_options
      )[0].resource_record_value
    }
  }
}

resource "aws_route53_record" "validation" {
  for_each = local.validation_options
  zone_id  = aws_route53_zone.main.zone_id
  #name    = trimsuffix(each.value.name, ".")
  name = each.value.name
  type = each.value.type
  ttl  = 60

  records = [each.value.value]

  allow_overwrite = true
}

# -------------------------------------------------------
# REGIONAL CERTIFICATE VALIDATION
# -------------------------------------------------------

resource "aws_acm_certificate_validation" "regional_cert" {
  certificate_arn = aws_acm_certificate.regional_cert.arn

  validation_record_fqdns = [
    aws_route53_record.validation["regional"].fqdn
  ]
}

# -------------------------------------------------------
# CLOUDFRONT CERTIFICATE VALIDATION
# -------------------------------------------------------

resource "aws_acm_certificate_validation" "cf_cert" {
  provider        = aws.us_east_1
  certificate_arn = aws_acm_certificate.cf_cert.arn

  validation_record_fqdns = [
    aws_route53_record.validation["cloudfront"].fqdn
  ]
}
