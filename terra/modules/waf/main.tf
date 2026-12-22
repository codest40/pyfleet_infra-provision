
# =======================================================
# WAF MODULE - PYFLEET
# - Supports ALB (REGIONAL) & CloudFront (CLOUDFRONT)
# - Path-specific rate limiting
# - Admin route IP restriction
# - Country blocking
# - Optional CloudWatch logging
# =======================================================

locals {
  # Normalize paths so that /admin and /admin/
  # are treated as the same administrative route.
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

    precondition {
      condition = alltrue([
        for path in var.admin_paths :
        startswith(path, "/") && trim(path, "/") != ""
      ])

      error_message = "Every admin path must be a valid non-root URI path beginning with '/'."
    }
  }

  # -----------------------------------------------------
  # LOGIN RATE LIMIT
  # -----------------------------------------------------
  # Counts requests to /login only.
  # Requests to other application routes are excluded.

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

        scope_down_statement {
          byte_match_statement {
            search_string         = "/login"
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
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      sampled_requests_enabled   = true
      metric_name                = "login-rate-limit"
    }
  }

  # -----------------------------------------------------
  # API RATE LIMIT
  # -----------------------------------------------------
  # Counts requests to /api and its child routes.
  # Examples: /api, /api/users, /api/orders.
  # Does not match unrelated paths such as /apiary.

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

        scope_down_statement {
          or_statement {

            # Exact API root: /api
            statement {
              byte_match_statement {
                search_string         = "/api"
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

            # API child routes: /api/users, /api/orders, etc.
            statement {
              byte_match_statement {
                search_string         = "/api/"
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

    visibility_config {
      cloudwatch_metrics_enabled = true
      sampled_requests_enabled   = true
      metric_name                = "api-rate-limit"
    }
  }

  # -----------------------------------------------------
  # ADMIN ROUTE IP RESTRICTION
  # -----------------------------------------------------
  # One rule is created for each configured admin path.
  #
  # A request is blocked when:
  # 1. Its URI matches the configured path exactly
  #    or starts with that path followed by '/'.
  # 2. Its source IP is NOT in the admin IP set.
  #
  # Configure this restriction on the CloudFront Web ACL
  # to inspect viewer/client IP addresses.

  dynamic "rule" {
    for_each = (
      length(var.admin_paths) > 0 &&
      length(var.admin_ip_allowlist) > 0
    ) ? {
      for index, path in local.admin_path_roots :
      tostring(index) => path
    } : {}

    content {
      name     = "RestrictAdminRoute-${rule.key}"
      priority = 300 + tonumber(rule.key)

      action {
        block {}
      }

      statement {
        and_statement {

          # Match the administrative route.
          statement {
            or_statement {

              # Exact path match, e.g. /admin
              statement {
                byte_match_statement {
                  search_string         = rule.value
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
                  search_string         = "${rule.value}/"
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

          # Block when the source IP is not in the
          # configured administrative IP set.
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
        metric_name                = "restrict-admin-${rule.key}"
      }
    }
  }

  # -----------------------------------------------------
  # COUNTRY BLOCKING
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

  # AWS WAF requires this prefix for its log groups.
  name              = "aws-waf-logs-${var.name}"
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
