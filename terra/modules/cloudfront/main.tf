
# =======================================================
# CLOUDFRONT
# =======================================================


data "aws_caller_identity" "current" {}

# -------------------------------------------------------
# CLOUDWATCH LOG GROUP
# -------------------------------------------------------
resource "aws_cloudwatch_log_group" "cf_logs" {
  count = var.enable_logging ? 1 : 0

  region            = "us-east-1"
  name              = "cloudfront-${var.name}"
  retention_in_days = 90

  tags = merge(var.tags, {
    Purpose = "CloudFront Access Logs"
  })
}

# -------------------------------------------------------
# CLOUDWATCH LOG RESOURCE POLICY
# -------------------------------------------------------
# Allows the AWS log delivery service to create log
# streams and publish CloudFront access log events.
resource "aws_cloudwatch_log_resource_policy" "cf_logs" {
  count = var.enable_logging ? 1 : 0

  region      = "us-east-1"
  resource_arn = aws_cloudwatch_log_group.cf_logs[0].arn

  policy_document = jsonencode({
    Version = "2012-10-17"

    Statement = [
      {
        Sid    = "AllowCloudFrontLogDelivery"
        Effect = "Allow"

        Principal = {
          Service = "delivery.logs.amazonaws.com"
        }

        Action = [
          "logs:CreateLogStream",
          "logs:PutLogEvents"
        ]

        Resource = [
          "${aws_cloudwatch_log_group.cf_logs[0].arn}:*"
        ]

        Condition = {
          StringEquals = {
            "aws:SourceAccount" = data.aws_caller_identity.current.account_id
          }

          ArnLike = {
            "aws:SourceArn" = "arn:aws:logs:us-east-1:${data.aws_caller_identity.current.account_id}:*"
          }
        }
      }
    ]
  })
}

# -------------------------------------------------------
# CLOUDFRONT LOG DELIVERY SOURCE
# -------------------------------------------------------
# Registers the CloudFront distribution as the source
# of ACCESS_LOGS.
resource "aws_cloudwatch_log_delivery_source" "cf_logs" {
  count = var.enable_logging ? 1 : 0

  region       = "us-east-1"
  name         = "cloudfront-${var.name}"
  log_type     = "ACCESS_LOGS"
  resource_arn = aws_cloudfront_distribution.this.arn

  tags = var.tags
}

# -------------------------------------------------------
# CLOUDWATCH LOG DELIVERY DESTINATION
# -------------------------------------------------------
# Defines the CloudWatch log group as the destination
# for CloudFront access logs.
resource "aws_cloudwatch_log_delivery_destination" "cf_logs" {
  count = var.enable_logging ? 1 : 0

  region        = "us-east-1"
  name          = "cloudfront-${var.name}-destination"
  output_format = "json"

  delivery_destination_configuration {
    destination_resource_arn = aws_cloudwatch_log_group.cf_logs[0].arn
  }

  tags = var.tags
}

# -------------------------------------------------------
# CLOUDWATCH LOG DELIVERY
# -------------------------------------------------------
# Connects the CloudFront source to the CloudWatch
# Logs destination.
resource "aws_cloudwatch_log_delivery" "cf_logs" {
  count = var.enable_logging ? 1 : 0

  region = "us-east-1"

  delivery_source_name = (
    aws_cloudwatch_log_delivery_source.cf_logs[0].name
  )

  delivery_destination_arn = (
    aws_cloudwatch_log_delivery_destination.cf_logs[0].arn
  )

  # Selected CloudFront access log fields.
  # Sensitive cookie and query-string values are excluded.
  record_fields = [
    "date",
    "time",
    "x-edge-location",
    "sc-bytes",
    "c-ip",
    "cs-method",
    "cs(Host)",
    "cs-uri-stem",
    "sc-status",
    "x-edge-result-type",
    "x-edge-request-id",
    "cs-protocol",
    "time-taken",
    "time-to-first-byte",
    "c-country"
  ]

  depends_on = [
    aws_cloudwatch_log_resource_policy.cf_logs
  ]
}


# =======================================================
# CLOUDFRONT DISTRIBUTION
# =======================================================

resource "aws_cloudfront_distribution" "this" {
  enabled         = true
  is_ipv6_enabled = true
  comment         = var.name

  aliases = [var.domain_name]

  # -----------------------------------------------------
  # ALB ORIGIN
  # -----------------------------------------------------
  origin {
    domain_name = var.origin_domain_name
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
