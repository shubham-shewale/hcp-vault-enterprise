# Security Hardening Module for HCP Vault Enterprise
# This module implements additional security controls and best practices

# KMS Key for CloudWatch Logs Encryption
resource "aws_kms_key" "cloudwatch_logs" {
  description             = "KMS key for CloudWatch logs encryption"
  deletion_window_in_days = 30
  enable_key_rotation     = true

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "Enable IAM User Permissions"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Action   = "kms:*"
        Resource = "*"
      },
      {
        Sid    = "Allow CloudWatch Logs to use the key"
        Effect = "Allow"
        Principal = {
          Service = "logs.amazonaws.com"
        }
        Action = [
          "kms:Encrypt",
          "kms:Decrypt",
          "kms:ReEncrypt*",
          "kms:GenerateDataKey*",
          "kms:DescribeKey"
        ]
        Resource = "*"
      }
    ]
  })

  tags = merge(
    {
      Name        = "${var.cluster_id}-cloudwatch-kms"
      Compliance  = "pci-dss"
      Purpose     = "log-encryption"
    },
    var.tags
  )
}

resource "aws_kms_alias" "cloudwatch_logs" {
  name          = "alias/${var.cluster_id}-cloudwatch-logs"
  target_key_id = aws_kms_key.cloudwatch_logs.key_id
}

# AWS Config Rules for PCI-DSS Compliance
resource "aws_config_config_rule" "vpc_flow_logs_enabled" {
  name = "${var.cluster_id}-vpc-flow-logs-enabled"

  source {
    owner             = "AWS"
    source_identifier = "VPC_FLOW_LOGS_ENABLED"
  }

  scope {
    compliance_resource_types = ["AWS::EC2::VPC"]
  }

  tags = merge(
    {
      Compliance = "pci-dss"
    },
    var.tags
  )
}

resource "aws_config_config_rule" "encrypted_volumes" {
  name = "${var.cluster_id}-encrypted-volumes"

  source {
    owner             = "AWS"
    source_identifier = "ENCRYPTED_VOLUMES"
  }

  tags = merge(
    {
      Compliance = "pci-dss"
    },
    var.tags
  )
}

resource "aws_config_config_rule" "cloudtrail_enabled" {
  name = "${var.cluster_id}-cloudtrail-enabled"

  source {
    owner             = "AWS"
    source_identifier = "CLOUD_TRAIL_ENABLED"
  }

  tags = merge(
    {
      Compliance = "pci-dss"
    },
    var.tags
  )
}

# Security Hub Integration
resource "aws_securityhub_account" "this" {
  count = var.enable_security_hub ? 1 : 0

  enable_default_standards = true
}

resource "aws_securityhub_standards_subscription" "pci_dss" {
  count = var.enable_security_hub ? 1 : 0

  standards_arn = "arn:aws:securityhub:us-east-1::standards/pci-dss/v/3.2.1"
  depends_on    = [aws_securityhub_account.this]
}

resource "aws_securityhub_standards_subscription" "cis" {
  count = var.enable_security_hub ? 1 : 0

  standards_arn = "arn:aws:securityhub:::ruleset/cis-aws-foundations-benchmark/v/1.2.0"
  depends_on    = [aws_securityhub_account.this]
}

# GuardDuty Integration
resource "aws_guardduty_detector" "this" {
  count = var.enable_guardduty ? 1 : 0

  enable = true

  datasources {
    s3_logs {
      enable = true
    }
    kubernetes {
      audit_logs {
        enable = false
      }
    }
    malware_protection {
      scan_ec2_instance_with_findings {
        ebs_volumes {
          enable = true
        }
      }
    }
  }

  tags = merge(
    {
      Name = "${var.cluster_id}-guardduty"
    },
    var.tags
  )
}

# WAF Rules for Enhanced Security
resource "aws_wafv2_rule_group" "vault_protection" {
  count = var.enable_waf ? 1 : 0

  name     = "${var.cluster_id}-vault-protection"
  scope    = "REGIONAL"
  capacity = 100

  rule {
    name     = "BlockCommonExploits"
    priority = 1

    statement {
      or_statement {
        statement {
          sqli_match_statement {
            field_to_match {
              all_query_arguments {}
            }
            text_transformation {
              priority = 1
              type     = "URL_DECODE"
            }
          }
        }

        statement {
          xss_match_statement {
            field_to_match {
              all_query_arguments {}
            }
            text_transformation {
              priority = 1
              type     = "URL_DECODE"
            }
          }
        }
      }
    }

    action {
      block {}
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name               = "${var.cluster_id}-block-common-exploits"
      sampled_requests_enabled  = true
    }
  }

  rule {
    name     = "RateLimitAPI"
    priority = 2

    statement {
      rate_based_statement {
        limit = 1000  # requests per 5 minutes
      }
    }

    action {
      block {}
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name               = "${var.cluster_id}-rate-limit-api"
      sampled_requests_enabled  = true
    }
  }

  visibility_config {
    cloudwatch_metrics_enabled = true
    metric_name               = "${var.cluster_id}-vault-protection"
    sampled_requests_enabled  = true
  }
}

# CloudWatch Alarms for Security Events
resource "aws_cloudwatch_metric_alarm" "unauthorized_api_calls" {
  alarm_name          = "${var.cluster_id}-unauthorized-api-calls"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "1"
  metric_name         = "UnauthorizedAttemptCount"
  namespace           = "AWS/Vault"
  period              = "300"
  statistic           = "Sum"
  threshold           = "5"
  alarm_description   = "Alert on unauthorized Vault API calls"
  alarm_actions       = var.security_alarm_sns_topic_arn != "" ? [var.security_alarm_sns_topic_arn] : []

  tags = merge(
    {
      Type = "security"
    },
    var.tags
  )
}

resource "aws_cloudwatch_metric_alarm" "failed_authentications" {
  alarm_name          = "${var.cluster_id}-failed-authentications"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "1"
  metric_name         = "FailedLoginCount"
  namespace           = "AWS/Vault"
  period              = "300"
  statistic           = "Sum"
  threshold           = "10"
  alarm_description   = "Alert on multiple failed authentication attempts"
  alarm_actions       = var.security_alarm_sns_topic_arn != "" ? [var.security_alarm_sns_topic_arn] : []

  tags = merge(
    {
      Type = "security"
    },
    var.tags
  )
}

# SNS Topic for Security Alerts
resource "aws_sns_topic" "security_alerts" {
  count = var.security_alarm_sns_topic_arn == "" ? 1 : 0

  name = "${var.cluster_id}-security-alerts"

  tags = merge(
    {
      Type = "security"
    },
    var.tags
  )
}

resource "aws_sns_topic_policy" "security_alerts" {
  count = var.security_alarm_sns_topic_arn == "" ? 1 : 0

  arn = aws_sns_topic.security_alerts[0].arn

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowCloudWatchAlarms"
        Effect = "Allow"
        Principal = {
          Service = "cloudwatch.amazonaws.com"
        }
        Action   = "sns:Publish"
        Resource = aws_sns_topic.security_alerts[0].arn
      }
    ]
  })
}

# Data source for current account
data "aws_caller_identity" "current" {}