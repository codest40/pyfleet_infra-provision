# =======================================================
# LOCAL AWS EMULATOR OVERRIDE
# =======================================================

provider "aws" {
  region = var.region

  skip_credentials_validation = true
  skip_metadata_api_check     = true
  skip_region_validation      = true
  skip_requesting_account_id  = true

  custom_ca_bundle = "/home/codest/.aws/emulator/9297/ca.pem"

  endpoints {
    # Networking and compute
    ec2                  = "https://127.0.0.1:9297"
    autoscaling          = "https://127.0.0.1:9297"
    elasticloadbalancing = "https://127.0.0.1:9297"

    # Container registry
    ecr = "https://127.0.0.1:9297"

    # Identity and access
    iam = "https://127.0.0.1:9297"
    sts = "https://127.0.0.1:9297"

    # Certificates and DNS
    acm     = "https://127.0.0.1:9297"
    route53 = "https://127.0.0.1:9297"

    # Content delivery
    cloudfront = "https://127.0.0.1:9297"

    # Monitoring and logging
    cloudwatch     = "https://127.0.0.1:9297"
    cloudwatchlogs = "https://127.0.0.1:9297"

    # Database
    rds = "https://127.0.0.1:9297"

    # Security
    wafv2 = "https://127.0.0.1:9297"

    # Storage and secrets
    s3             = "https://127.0.0.1:9297"
    secretsmanager = "https://127.0.0.1:9297"

    # Notifications and messaging
    sns = "https://127.0.0.1:9297"
    sqs = "https://127.0.0.1:9297"

    # Cost management
    budgets = "https://127.0.0.1:9297"

    # Other existing services
    dynamodb = "https://127.0.0.1:9297"
  }
}

# =======================================================
# US-EAST-1 PROVIDER OVERRIDE
# Required for CloudFront ACM certificates and CloudFront WAF
# =======================================================

provider "aws" {
  alias  = "us_east_1"
  region = "us-east-1"

  skip_credentials_validation = true
  skip_metadata_api_check     = true
  skip_region_validation      = true
  skip_requesting_account_id  = true

  custom_ca_bundle = "/home/codest/.aws/emulator/9297/ca.pem"

  endpoints {
    ec2                  = "https://127.0.0.1:9297"
    autoscaling          = "https://127.0.0.1:9297"
    elasticloadbalancing = "https://127.0.0.1:9297"
    ecr                  = "https://127.0.0.1:9297"
    iam                  = "https://127.0.0.1:9297"
    sts                  = "https://127.0.0.1:9297"
    acm                  = "https://127.0.0.1:9297"
    route53              = "https://127.0.0.1:9297"
    cloudfront           = "https://127.0.0.1:9297"
    cloudwatch           = "https://127.0.0.1:9297"
    cloudwatchlogs       = "https://127.0.0.1:9297"
    rds                  = "https://127.0.0.1:9297"
    wafv2                = "https://127.0.0.1:9297"
    s3                   = "https://127.0.0.1:9297"
    secretsmanager       = "https://127.0.0.1:9297"
    sns                  = "https://127.0.0.1:9297"
    sqs                  = "https://127.0.0.1:9297"
    budgets              = "https://127.0.0.1:9297"
    dynamodb             = "https://127.0.0.1:9297"
  }
}
