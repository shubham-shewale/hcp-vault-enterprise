# KMS key for encryption (PCI-DSS compliance)
resource "aws_kms_key" "this" {
  description             = "KMS key for Vault encryption"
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
        Sid    = "Allow Vault to use the key"
        Effect = "Allow"
        Principal = {
          AWS = var.vault_agent_role_arn
        }
        Action = [
          "kms:Decrypt",
          "kms:DescribeKey",
          "kms:Encrypt",
          "kms:GenerateDataKey",
          "kms:ReEncrypt*"
        ]
        Resource = "*"
      }
    ]
  })

  tags = merge(
    {
      Name = "${var.cluster_id}-kms-key"
    },
    var.tags
  )
}

resource "aws_kms_alias" "this" {
  name          = "alias/${var.cluster_id}-vault-key"
  target_key_id = aws_kms_key.this.key_id
}

# CloudTrail for audit logging
resource "aws_cloudtrail" "this" {
  name                          = "${var.cluster_id}-cloudtrail"
  s3_bucket_name                = aws_s3_bucket.cloudtrail.id
  s3_key_prefix                 = "cloudtrail"
  include_global_service_events = true
  is_multi_region_trail         = true
  enable_log_file_validation    = true

  event_selector {
    read_write_type           = "All"
    include_management_events = true

    data_resource {
      type   = "AWS::S3::Object"
      values = ["arn:aws:s3:::${var.cluster_id}-vault-secrets/*"]
    }
  }

  tags = merge(
    {
      Name = "${var.cluster_id}-cloudtrail"
    },
    var.tags
  )
}

resource "aws_s3_bucket" "cloudtrail" {
  bucket = "${var.cluster_id}-cloudtrail-logs"

  tags = merge(
    {
      Name = "${var.cluster_id}-cloudtrail-logs"
    },
    var.tags
  )
}

resource "aws_s3_bucket_versioning" "cloudtrail" {
  bucket = aws_s3_bucket.cloudtrail.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "cloudtrail" {
  bucket = aws_s3_bucket.cloudtrail.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.this.arn
      sse_algorithm     = "aws:kms"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "cloudtrail" {
  bucket = aws_s3_bucket.cloudtrail.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# CloudWatch log group for Vault logs
resource "aws_cloudwatch_log_group" "vault" {
  name              = "/aws/vault/${var.cluster_id}"
  retention_in_days = var.log_retention_days
  kms_key_id        = aws_kms_key.this.arn

  tags = merge(
    {
      Name        = "${var.cluster_id}-vault-logs"
      Compliance  = "pci-dss"
      Purpose     = "audit-logs"
    },
    var.tags
  )
}

# CloudWatch dashboard for Vault monitoring
resource "aws_cloudwatch_dashboard" "vault" {
  dashboard_name = "${var.cluster_id}-vault-dashboard"

  dashboard_body = jsonencode({
    widgets = [
      {
        type   = "metric"
        x      = 0
        y      = 0
        width  = 12
        height = 6

        properties = {
          metrics = [
            ["AWS/EC2", "CPUUtilization", "AutoScalingGroupName", var.vault_asg_name]
          ]
          view    = "timeSeries"
          stacked = false
          region  = var.region
          title   = "Vault Agent CPU Utilization"
          period  = 300
        }
      },
      {
        type   = "metric"
        x      = 12
        y      = 0
        width  = 12
        height = 6

        properties = {
          metrics = [
            ["AWS/ApplicationELB", "RequestCount", "LoadBalancer", var.alb_arn_suffix]
          ]
          view    = "timeSeries"
          stacked = false
          region  = var.region
          title   = "ALB Request Count"
          period  = 300
        }
      },
      {
        type   = "log"
        x      = 0
        y      = 6
        width  = 24
        height = 6

        properties = {
          query = "SOURCE '${aws_cloudwatch_log_group.vault.name}' | fields @timestamp, @message | sort @timestamp desc | limit 100"
          region = var.region
          title  = "Recent Vault Logs"
        }
      }
    ]
  })
}

# SNS topic for alerts
resource "aws_sns_topic" "alerts" {
  name = "${var.cluster_id}-vault-alerts"

  tags = merge(
    {
      Name = "${var.cluster_id}-vault-alerts"
    },
    var.tags
  )
}

# CloudWatch alarms
resource "aws_cloudwatch_metric_alarm" "vault_high_cpu" {
  alarm_name          = "${var.cluster_id}-vault-high-cpu"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = "2"
  metric_name         = "CPUUtilization"
  namespace           = "AWS/EC2"
  period              = "300"
  statistic           = "Average"
  threshold           = "80"
  alarm_description   = "Vault agent CPU utilization is too high"
  alarm_actions       = [aws_sns_topic.alerts.arn]

  dimensions = {
    AutoScalingGroupName = var.vault_asg_name
  }
}

resource "aws_cloudwatch_metric_alarm" "vault_low_memory" {
  alarm_name          = "${var.cluster_id}-vault-low-memory"
  comparison_operator = "LessThanThreshold"
  evaluation_periods  = "2"
  metric_name         = "MemoryUtilization"
  namespace           = "System/Linux"
  period              = "300"
  statistic           = "Average"
  threshold           = "20"
  alarm_description   = "Vault agent memory utilization is too low"
  alarm_actions       = [aws_sns_topic.alerts.arn]

  dimensions = {
    AutoScalingGroupName = var.vault_asg_name
  }
}

# Config rule for PCI-DSS compliance
resource "aws_config_config_rule" "s3_bucket_versioning" {
  name = "${var.cluster_id}-s3-versioning-enabled"

  source {
    owner             = "AWS"
    source_identifier = "S3_BUCKET_VERSIONING_ENABLED"
  }

  scope {
    compliance_resource_types = ["AWS::S3::Bucket"]
  }

  tags = merge(
    {
      Name = "${var.cluster_id}-s3-versioning-rule"
    },
    var.tags
  )
}

data "aws_caller_identity" "current" {}