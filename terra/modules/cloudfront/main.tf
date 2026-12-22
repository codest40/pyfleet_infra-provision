# -------------------------------------------------------
# CLOUDWATCH LOG GROUP
# -------------------------------------------------------
resource "aws_cloudwatch_log_group" "cf_logs" {
  count = var.enable_logging ? 1 : 0

  name              = "/aws/cloudfront/${var.name}"
  retention_in_days = 90

  tags = merge(var.tags, {
    Purpose = "CloudFront logs"
  })
}

# -------------------------------------------------------
# CLOUDFRONT DISTRIBUTION
# -------------------------------------------------------
resource "aws_cloudfront_distribution" "this" {
  enabled         = true
  is_ipv6_enabled = true
  comment         = var.name

  # -----------------------------------------------------
  # ALB ORIGIN
  # -----------------------------------------------------
  origin {
    domain_name = var.alb_dns_name
    origin_id   = "alb-origin"

    # Secret header sent by CloudFront to the ALB.
    # The regional WAF validates this header before
    # allowing the request through to the ALB.
    custom_header {
      name  = var.origin_header_name
      value = var.origin_header_value
    }

    custom_origin_config {
      http_port              = 80
      https_port             = 443
      origin_protocol_policy = "https-only"
      origin_ssl_protocols   = ["TLSv1.2"]
    }
  }

  # -----------------------------------------------------
  # DEFAULT CACHE BEHAVIOUR
  # -----------------------------------------------------
  default_cache_behavior {
    target_origin_id       = "alb-origin"
    viewer_protocol_policy = "redirect-to-https"

    allowed_methods = var.allowed_methods
    cached_methods  = var.cached_methods

    compress = true

    forwarded_values {
      query_string = true
      headers      = ["Authorization"]

      cookies {
        forward = "all"
      }
    }
  }

  # -----------------------------------------------------
  # DISTRIBUTION SETTINGS
  # -----------------------------------------------------
  price_class = "PriceClass_100"

  # -----------------------------------------------------
  # VIEWER CERTIFICATE
  # -----------------------------------------------------
  viewer_certificate {
    acm_certificate_arn       = var.certificate_arn
    ssl_support_method        = "sni-only"
    minimum_protocol_version = "TLSv1.2_2021"
  }

  # -----------------------------------------------------
  # GEO RESTRICTIONS
  # -----------------------------------------------------
  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  # -----------------------------------------------------
  # CLOUDFRONT WAF
  # -----------------------------------------------------
  web_acl_id = var.web_acl_arn

  tags = var.tags
}