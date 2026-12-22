
# =======================================================
# WAF MODULE - PYFLEET
# - Supports ALB (REGIONAL) & CloudFront (CLOUDFRONT)
# - Path-specific rate limiting
# - Admin route IP restriction
# - Country blocking
# - CloudFront origin-header validation
# - Optional CloudWatch logging
# =======================================================

locals {
  # Normalize administrative paths so /admin and /admin/
  # are treated as the same route.
  # distinct() prevents duplicate rules.
  admin_path_roots = distinct([
    for path in var.admin_paths : trimsuffix(path, "/")
  ])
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
    # Admin routes require an IP allowlist.
    precondition {
      condition = (
        length(var.admin_paths) == 0 ||
        length(var.admin_ip_allowlist) > 0
      )

      error_message = "admin_paths cannot be configured without at least one admin IP in admin_ip_allowlist."
    }

    # Validate administrative paths.
    precondition {
      condition = alltrue([
        for path in var.admin_paths :
        startswith(path, "/") && trim(path, "/") != ""
      ])

      error_message = "Every admin path must be a valid non-root URI path beginning with '/'."
    }

    # Origin-header validation is only for the regional ALB WAF.
    precondition {
      condition = (
        !var.enable_origin_header_validation ||
        (
          var.scope == "REGIONAL" &&
          trim(var.origin_header_name) != "" &&
          trim(var.origin_header_value) != ""
        )
      )

      error_message = "Origin-header validation requires REGIONAL scope and non-empty header name and value."
    }
  }

  # -----------------------------------------------------
  # LOGIN RATE LIMIT
  # -----------------------------------------------------
  # CloudFront WAF only.
  # Counts requests to /login exactly.
  # Other application routes are excluded.

  dynamic "rule" {
    for_each = var.enable_rate_limiting ? [1] : []

    content {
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
  }

  # -----------------------------------------------------
  # API RATE LIMIT
  # -----------------------------------------------------
  # CloudFront WAF only.
  # Counts /API and its child routes.

  dynamic "rule" {
    for_each = var.enable_rate_limiting ? [1] : []

    content {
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

              # API child ruoutes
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
  }

  # -----------------------------------------------------
  # ADMIN ROUTE IP RESTRICTION
  # -----------------------------------------------------
  # CloudFront WAF only.
  #
  # One rule is created for each configured admin path.
  #
  # A request is blocked when:
  # 1. Its URI matches the configured path exactly
  #    or starts with that path followed by '/'.
  # 2. Its source IP is NOT in the admin IP set.
  #
  # This allows trusted IPs to access administrative
  # routes without granting them unrestricted access
  # to other application routes.

  dynamic "rule" {
    for_each = (
      length(local.admin_path_roots) > 0 &&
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

          # Block when the source IP is not allowlisted.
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
  # CLOUDFRONT ORIGIN HEADER VALIDATION
  # -----------------------------------------------------
  # Regional ALB WAF only.
  #
  # CloudFront sends a custom header with requests
  # forwarded to the ALB.
  #
  # Requests are blocked if the expected header is
  # missing or its value does not match.
  #
  # The header name and secret value are supplied
  # through Terraform variables.

  dynamic "rule" {
    for_each = var.enable_origin_header_validation ? [1] : []

    content {
      name     = "ValidateCloudFrontOrigin"
      priority = 100

      action {
        block {}
      }

      statement {
        not_statement {
          statement {
            byte_match_statement {
              search_string         = var.origin_header_value
              positional_constraint = "EXACTLY"

              field_to_match {
                single_header {
                  name = lower(var.origin_header_name)
                }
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
        metric_name                = "validate-cloudfront-origin"
      }
    }
  }

  # -----------------------------------------------------
  # COUNTRY BLOCKING
  # -----------------------------------------------------
  # CloudFront WAF only in the current architecture.
  #
  # Requests originating from configured countries
  # are blocked.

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

  # Redact application authorization credentials.
  redacted_fields {
    single_header {
      name = "authorization"
    }
  }

  # Redact the CloudFront origin verification secret
  # whenever origin-header validation is enabled.
  dynamic "redacted_fields" {
    for_each = var.enable_origin_header_validation ? [1] : []

    content {
      single_header {
        name = lower(var.origin_header_name)
      }
    }
  }
}
