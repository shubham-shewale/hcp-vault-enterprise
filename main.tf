# Moved to versions.tf for better organization

terraform {
  backend "s3" {
    bucket         = "${var.cluster_id}-terraform-state"
    key            = "hcp-vault-enterprise/terraform.tfstate"
    region         = var.aws_region
    encrypt        = true
    dynamodb_table = "${var.cluster_id}-terraform-locks"
    kms_key_id     = "alias/terraform-state-key"
  }
}

# Data source for current AWS account and region
data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

# Data source for available availability zones
data "aws_availability_zones" "available" {
  state = "available"

  # Filter to only use zones that support the instance types we need
  filter {
    name   = "opt-in-status"
    values = ["opt-in-not-required"]
  }
}

provider "hcp" {
  # HCP credentials should be set via environment variables
  # HCP_CLIENT_ID and HCP_CLIENT_SECRET
  # Consider using HCP credentials helper or AWS Secrets Manager for production
}

provider "aws" {
  region = var.aws_region

  # Enhanced provider configuration with retry and timeout settings
  retry_mode      = "adaptive"
  retry_max_attempts = 3

  assume_role_with_web_identity {
    web_identity_token_file = var.aws_web_identity_token_file
    role_arn                = var.aws_role_arn
  }

  default_tags {
    tags = {
      Environment   = var.environment
      Project       = "hcp-vault-enterprise"
      ManagedBy     = "terraform"
      Owner         = var.owner
      CostCenter    = var.cost_center
      BackupSchedule = var.backup_schedule
    }
  }
}

provider "vault" {
  address = hcp_vault_cluster.main.vault_public_endpoint_url
  token   = hcp_vault_cluster_admin_token.main.token

  # Add timeout and retry configuration
  max_retries    = 3
  retry_interval = 5

  # Skip TLS verification only in development
  skip_tls_verify = var.environment == "development"
}

# HCP Vault Cluster with enhanced configuration
resource "hcp_vault_cluster" "main" {
  cluster_id      = var.cluster_id
  hvn_id          = hcp_hvn.main.hvn_id
  tier            = var.vault_tier
  public_endpoint = var.enable_public_endpoint

  # Enable audit logging with conditional configuration
  dynamic "audit_log_config" {
    for_each = var.enable_audit_logging ? [1] : []
    content {
      datadog_api_key = var.datadog_api_key != "" ? var.datadog_api_key : null
      grafana_endpoint = var.grafana_endpoint != "" ? var.grafana_endpoint : null
      grafana_user     = var.grafana_user != "" ? var.grafana_user : null
      grafana_password = var.grafana_password != "" ? var.grafana_password : null
    }
  }

  # Major version upgrade config
  major_version_upgrade_config {
    upgrade_type            = var.upgrade_type
    maintenance_window_day  = var.maintenance_window_day
    maintenance_window_time = var.maintenance_window_time
  }

  # Add timeouts for long-running operations
  timeouts {
    create = "30m"
    update = "20m"
    delete = "30m"
  }

  # Lifecycle management
  lifecycle {
    prevent_destroy = var.prevent_destroy

    # Ignore changes to audit log config to prevent recreation
    ignore_changes = [
      audit_log_config[0].datadog_api_key,
      audit_log_config[0].grafana_password
    ]
  }

  depends_on = [hcp_hvn.main]
}

# HCP HVN (HashiCorp Virtual Network) with validation
resource "hcp_hvn" "main" {
  hvn_id         = var.hvn_id
  cloud_provider = "aws"
  region         = var.aws_region
  cidr_block     = var.hvn_cidr_block

  # Add timeouts for HVN creation
  timeouts {
    create = "10m"
    delete = "10m"
  }

  # Lifecycle management
  lifecycle {
    prevent_destroy = var.prevent_destroy
  }
}

# HCP Vault Admin Token with enhanced security
resource "hcp_vault_cluster_admin_token" "main" {
  cluster_id = hcp_vault_cluster.main.cluster_id

  # Add timeouts
  timeouts {
    create = "5m"
    delete = "5m"
  }

  # Lifecycle management - prevent recreation unless necessary
  lifecycle {
    prevent_destroy = var.prevent_destroy

    # Replace token if cluster is recreated
    replace_triggered_by = [hcp_vault_cluster.main]
  }

  depends_on = [hcp_vault_cluster.main]
}

# AWS VPC for Vault agents with standardized naming
module "vpc" {
  source = "./modules/vpc"

  vpc_name             = local.vpc_name
  vpc_cidr             = var.vpc_cidr_block
  availability_zones   = local.availability_zones
  private_subnets      = local.private_subnets
  public_subnets       = local.public_subnets
  enable_nat_gateway   = local.enable_nat_gateway
  single_nat_gateway   = local.single_nat_gateway
  enable_dns_hostnames = var.enable_dns_hostnames
  enable_dns_support   = var.enable_dns_support

  # Enhanced security and compliance
  enable_flow_log      = local.audit_config.enable_flow_logs
  flow_log_retention_in_days = local.audit_config.log_retention_days
  flow_log_kms_key_id   = var.enable_encryption_at_rest ? module.monitoring.kms_key_arn : null

  tags = merge(local.common_tags, {
    Component = "vpc"
    Purpose   = "vault-networking"
  })
}

# Security groups with standardized naming
module "security_groups" {
  source = "./modules/security-groups"

  vpc_id                    = module.vpc.vpc_id
  name_prefix              = local.name_prefix
  allowed_ssh_cidr_blocks  = var.allowed_ssh_cidr_blocks
  allowed_monitoring_cidr_blocks = var.allowed_monitoring_cidr_blocks

  # Enable database security group if database is configured
  create_database_sg       = var.db_host != ""
  database_port           = var.db_port

  # Enable monitoring security group for PCI-DSS compliance
  create_monitoring_sg     = local.pci_dss_enabled

  tags = merge(local.common_tags, {
    Component = "security-groups"
    Purpose   = "vault-security"
  })
}

# Vault agents auto scaling group with standardized configuration
module "vault_agents" {
  source = "./modules/vault-agents"

  cluster_id         = var.cluster_id
  vpc_id             = module.vpc.vpc_id
  private_subnets    = module.vpc.private_subnets
  security_group_ids = [module.security_groups.vault_agents_sg_id]
  vault_cluster_id   = hcp_vault_cluster.main.cluster_id
  vault_public_endpoint = hcp_vault_cluster.main.vault_public_endpoint_url
  vault_namespace    = var.vault_namespace
  region             = var.aws_region
  target_group_arns  = [module.load_balancer.target_group_arn]

  # Auto scaling configuration from locals
  desired_capacity   = local.instance_config.desired_capacity
  max_size          = local.instance_config.max_size
  min_size          = local.instance_config.min_size
  instance_type     = local.instance_config.type

  # KMS key for encryption
  kms_key_arn       = var.enable_encryption_at_rest ? module.monitoring.kms_key_arn : null

  tags = merge(local.common_tags, {
    Component = "vault-agents"
    Purpose   = "vault-cluster"
  })

  depends_on = [
    hcp_vault_cluster.main,
    module.vpc,
    module.security_groups,
    module.load_balancer
  ]
}

# Load balancer for Vault agents with standardized configuration
module "load_balancer" {
  source = "./modules/load-balancer"

  name_prefix              = local.name_prefix
  vpc_id                   = module.vpc.vpc_id
  public_subnets           = module.vpc.public_subnets
  security_groups          = [module.security_groups.alb_sg_id]
  certificate_arn          = local.lb_config.certificate_arn
  ssl_policy              = local.lb_config.ssl_policy
  enable_deletion_protection = var.prevent_destroy

  # WAF configuration for PCI-DSS compliance
  enable_waf              = local.lb_config.enable_waf
  rate_limit              = local.lb_config.rate_limit
  alarm_sns_topic_arn     = local.monitoring_enabled ? module.monitoring.sns_topic_arn : null

  tags = merge(local.common_tags, {
    Component = "load-balancer"
    Purpose   = "vault-access"
  })

  depends_on = [
    module.vpc,
    module.security_groups
  ]
}

# Monitoring and logging with standardized configuration
module "monitoring" {
  source = "./modules/monitoring"

  cluster_id         = var.cluster_id
  vpc_id             = module.vpc.vpc_id
  private_subnets    = module.vpc.private_subnets
  vault_agent_role_arn = module.vault_agents.iam_role_arn
  vault_asg_name     = module.vault_agents.autoscaling_group_name
  alb_arn_suffix     = module.load_balancer.alb_arn_suffix
  region             = var.aws_region
  log_retention_days = local.audit_config.log_retention_days

  tags = merge(local.common_tags, {
    Component = "monitoring"
    Purpose   = "observability"
  })

  depends_on = [
    module.vpc,
    module.vault_agents,
    module.load_balancer
  ]
}