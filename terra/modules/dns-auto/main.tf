# =======================================================
# ROUTE 53 DNS
# =======================================================

# -------------------------------------------------------
# APPLICATION DOMAIN -> CLOUDFRONT
# -------------------------------------------------------

resource "aws_route53_record" "cloudfront_a" {
  zone_id = var.route53_zone_id
  name    = var.domain_name
  type    = "A"

  alias {
    name                   = var.cloudfront_domain
    zone_id                = var.cloudfront_zone
    evaluate_target_health = false
  }
}

# IPv6 support for CloudFront
resource "aws_route53_record" "cloudfront_aaaa" {
  zone_id = var.route53_zone_id
  name    = var.domain_name
  type    = "AAAA"

  alias {
    name                   = var.cloudfront_domain
    zone_id                = var.cloudfront_zone
    evaluate_target_health = false
  }
}

# -------------------------------------------------------
# ORIGIN DOMAIN -> ALB
# -------------------------------------------------------

resource "aws_route53_record" "origin" {
  zone_id = var.route53_zone_id
  name    = var.origin_domain_name
  type    = "A"

  alias {
    name                   = var.alb_dns_name
    zone_id                = var.alb_zone_id
    evaluate_target_health = true
  }
}

# =======================================================
# OUTPUTS
# =======================================================

output "application_fqdn" {
  description = "Application hostname pointing to CloudFront"
  value       = aws_route53_record.cloudfront_a.fqdn
}

output "origin_fqdn" {
  description = "Origin hostname pointing to ALB"
  value       = aws_route53_record.origin.fqdn
}
