# Standardized naming conventions and common configurations
# This file centralizes all naming patterns and common values

locals {
  # Standardized naming prefix
  name_prefix = "${var.environment}-${var.cluster_id}"

  # Common tags applied to all resources
  common_tags = {
    Environment   = var.environment
    Project       = "hcp-vault-enterprise"
    ManagedBy     = "terraform"
    Owner         = var.owner != "" ? var.owner : "platform-team"
    CostCenter    = var.cost_center != "" ? var.cost_center : "security"
    Compliance    = var.enable_pci_dss ? "pci-dss" : "standard"
    BackupSchedule = var.backup_schedule
    CreatedBy     = "terraform"
    CreatedDate   = formatdate("YYYY-MM-DD", timestamp())
  }

  # Resource-specific naming patterns
  vpc_name = "${local.name_prefix}-vpc"
  alb_name = "${local.name_prefix}-alb"
  asg_name = "${local.name_prefix}-vault-agents"

  # Security group names
  sg_vault_agents = "${local.name_prefix}-vault-agents"
  sg_alb         = "${local.name_prefix}-alb"
  sg_database    = "${local.name_prefix}-database"
  sg_monitoring  = "${local.name_prefix}-monitoring"

  # IAM role names
  iam_vault_agent_role = "${local.name_prefix}-vault-agent-role"
  iam_vault_agent_profile = "${local.name_prefix}-vault-agent-profile"

  # KMS key aliases
  kms_vault_key_alias = "alias/${local.name_prefix}-vault-key"
  kms_logs_key_alias  = "alias/${local.name_prefix}-logs-key"

  # CloudWatch log groups
  log_group_vault = "/aws/vault/${var.cluster_id}"
  log_group_flow_logs = "/aws/vpc/flow-log/${local.vpc_name}"

  # S3 bucket names
  s3_terraform_state = "${var.cluster_id}-terraform-state"
  s3_cloudtrail_logs = "${var.cluster_id}-cloudtrail-logs"

  # DynamoDB table names
  dynamodb_terraform_locks = "${var.cluster_id}-terraform-locks"

  # SNS topic names
  sns_alerts = "${local.name_prefix}-alerts"
  sns_security_alerts = "${local.name_prefix}-security-alerts"

  # CloudWatch dashboard names
  dashboard_vault = "${local.name_prefix}-vault-dashboard"

  # Availability zones (limited to first 3 for consistency)
  availability_zones = slice(data.aws_availability_zones.available.names, 0, 3)

  # Subnet calculations
  private_subnets = [for i, az in local.availability_zones : cidrsubnet(var.vpc_cidr_block, 8, i)]
  public_subnets  = [for i, az in local.availability_zones : cidrsubnet(var.vpc_cidr_block, 8, i + 100)]

  # Database configuration
  db_config = var.db_credentials_secret_id != "" ? jsondecode(
    data.aws_secretsmanager_secret_version.db_credentials[0].secret_string
  ) : {
    username = var.db_username
    password = var.db_password
  }

  # Monitoring configuration
  monitoring_enabled = var.enable_monitoring
  pci_dss_enabled = var.enable_pci_dss

  # Network configuration
  enable_nat_gateway = var.enable_nat_gateway
  single_nat_gateway = var.single_nat_gateway

  # Instance configuration
  instance_config = {
    type = var.instance_type
    desired_capacity = var.desired_capacity
    max_size = var.max_size
    min_size = var.min_size
  }

  # Load balancer configuration
  lb_config = {
    certificate_arn = var.certificate_arn
    ssl_policy = var.ssl_policy
    enable_waf = var.enable_pci_dss
    rate_limit = var.rate_limit
  }

  # Audit and compliance configuration
  audit_config = {
    log_retention_days = var.log_retention_days
    enable_flow_logs = var.enable_pci_dss
    enable_cloudtrail = true
    enable_config_rules = var.enable_pci_dss
  }
}

# Data sources for dynamic configuration
data "aws_caller_identity" "current" {}

data "aws_region" "current" {}

data "aws_availability_zones" "available" {
  state = "available"

  filter {
    name   = "opt-in-status"
    values = ["opt-in-not-required"]
  }
}

# AWS Secrets Manager for database credentials (if configured)
data "aws_secretsmanager_secret_version" "db_credentials" {
  count     = var.db_credentials_secret_id != "" ? 1 : 0
  secret_id = var.db_credentials_secret_id
}