
# =======================================================
# WAF MODULE - PYFLEET
# - Supports ALB (REGIONAL) & CloudFront (CLOUDFRONT)
# - Rate limiting
# - Admin route IP restriction
# - Country blocking
# - Optional CloudWatch logging
# =======================================================

locals {
  # Normalize paths so that both /admin and /admin/ work.
  # Each configured path will match the exact path and its
  # child paths, without matching unrelated paths such as
  # /administrator.
  admin_path_roots = [
    for path in var.admin_paths : trimsuffix(path, "/")
  ]
}

resource "aws_wafv2_web_acl" "this" {
  name  = var.name
  scope = var.scope

  default_action {
    allow {}
  }

  visibility_config {
    cloudwatch_metrics_enabled = true
    sampled_requests_enabled   = true
    metric_name                = replace(var.name, "_", "-")
  }

  tags = var.tags

  lifecycle {
    precondition {
      condition = (
        length(var.admin_paths) == 0 ||
        length(var.admin_ip_allowlist) > 0
      )
      error_message = "admin_paths cannot be configured without at least one admin IP in admin_ip_allowlist."
    }
  }

  # -----------------------------------------------------
  # Login rate limit
  # -----------------------------------------------------
  # Note: This currently applies globally to requests
  # inspected by this Web ACL, not only to /login.
  rule {
    name     = "LoginRateLimit"
    priority = 100

    action {
      block {}
    }

    statement {
      rate_based_statement {
        limit              = var.login_rate_limit
        aggregate_key_type = "IP"
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      sampled_requests_enabled   = true
      metric_name                = "login-rate-limit"
    }
  }

  # -----------------------------------------------------
  # API rate limit
  # -----------------------------------------------------
  # Note: This currently applies globally to requests
  # inspected by this Web ACL, not only to API endpoints.
  rule {
    name     = "ApiRateLimit"
    priority = 200

    action {
      block {}
    }

    statement {
      rate_based_statement {
        limit              = var.api_rate_limit
        aggregate_key_type = "IP"
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      sampled_requests_enabled   = true
      metric_name                = "api-rate-limit"
    }
  }

  # -----------------------------------------------------
  # Restrict administrative routes to trusted IPs
  # -----------------------------------------------------
  # This rule is created only when both admin_paths and
  # admin_ip_allowlist contain values.
  #
  # Requests are blocked when:
  # 1. Their URI matches an administrative path.
  # 2. Their source IP is NOT in the admin IP set.
  #
  # This should be enabled on the CloudFront Web ACL,
  # where WAF sees the actual viewer/client IP.
  dynamic "rule" {
    for_each = (
      length(var.admin_paths) > 0 &&
      length(var.admin_ip_allowlist) > 0
    ) ? [1] : []

    content {
      name     = "RestrictAdminRoutes"
      priority = 300

      action {
        block {}
      }

      statement {
        and_statement {

          # Match any configured administrative path.
          statement {
            or_statement {

              dynamic "statement" {
                for_each = local.admin_path_roots

                content {
                  # Match either the exact path or its
                  # child paths.
                  or_statement {

                    # Exact path match, e.g. /admin
                    statement {
                      byte_match_statement {
                        search_string         = statement.value
                        positional_constraint = "EXACTLY"

                        field_to_match {
                          uri_path {}
                        }

                        text_transformation {
                          priority = 0
                          type     = "NONE"
                        }
                      }
                    }

                    # Child path match, e.g. /admin/users
                    statement {
                      byte_match_statement {
                        search_string         = "${statement.value}/"
                        positional_constraint = "STARTS_WITH"

                        field_to_match {
                          uri_path {}
                        }

                        text_transformation {
                          priority = 0
                          type     = "NONE"
                        }
                      }
                    }
                  }
                }
              }
            }
          }

          # The source IP must NOT belong to the admin
          # IP set for this blocking rule to match.
          statement {
            not_statement {
              statement {
                ip_set_reference_statement {
                  arn = aws_wafv2_ip_set.admin[0].arn
                }
              }
            }
          }
        }
      }

      visibility_config {
        cloudwatch_metrics_enabled = true
        sampled_requests_enabled   = true
        metric_name                = "restrict-admin-routes"
      }
    }
  }

  # -----------------------------------------------------
  # Country blocking
  # -----------------------------------------------------
  dynamic "rule" {
    for_each = var.blocked_countries

    content {
      name     = "BlockCountry-${rule.value}"
      priority = 1000 + index(var.blocked_countries, rule.value)

      action {
        block {}
      }

      statement {
        geo_match_statement {
          country_codes = [rule.value]
        }
      }

      visibility_config {
        cloudwatch_metrics_enabled = true
        sampled_requests_enabled   = true
        metric_name                = "block-country-${lower(rule.value)}"
      }
    }
  }
}

# =======================================================
# ADMIN IP SET
# =======================================================

resource "aws_wafv2_ip_set" "admin" {
  count = length(var.admin_ip_allowlist) > 0 ? 1 : 0

  name               = "${var.name}-admin-ips"
  scope              = var.scope
  ip_address_version = "IPV4"
  addresses          = var.admin_ip_allowlist

  tags = var.tags
}

# =======================================================
# CLOUDWATCH LOGGING
# =======================================================

resource "aws_cloudwatch_log_group" "waf_logs" {
  count = var.enable_logging ? 1 : 0

  name              = "/waf/${var.name}"
  retention_in_days = 90

  tags = merge(var.tags, {
    Purpose = "WAF Logs"
  })
}

resource "aws_wafv2_web_acl_logging_configuration" "this" {
  count = var.enable_logging ? 1 : 0

  resource_arn            = aws_wafv2_web_acl.this.arn
  log_destination_configs = [aws_cloudwatch_log_group.waf_logs[0].arn]

  redacted_fields {
    single_header {
      name = "Authorization"
    }
  }
}
