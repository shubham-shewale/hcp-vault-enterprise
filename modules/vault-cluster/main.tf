# Vault Cluster Module - Abstraction Layer
# This module provides a clean interface for creating and managing HCP Vault clusters
# with all supporting infrastructure components

locals {
  # Module-specific naming
  cluster_name = "${var.environment}-${var.cluster_id}"
  hvn_name     = "${var.environment}-${var.hvn_id}"

  # Common tags for all resources in this module
  module_tags = merge(var.tags, {
    Module    = "vault-cluster"
    Component = "core-infrastructure"
  })
}

# HCP HVN (HashiCorp Virtual Network)
resource "hcp_hvn" "main" {
  hvn_id         = local.hvn_name
  cloud_provider = "aws"
  region         = var.aws_region
  cidr_block     = var.hvn_cidr_block

  timeouts {
    create = "10m"
    delete = "10m"
  }

  lifecycle {
    prevent_destroy = var.prevent_destroy
  }

  tags = local.module_tags
}

# HCP Vault Cluster with comprehensive configuration
resource "hcp_vault_cluster" "main" {
  cluster_id      = var.cluster_id
  hvn_id          = hcp_hvn.main.hvn_id
  tier            = var.vault_tier
  public_endpoint = var.enable_public_endpoint

  # Conditional audit logging configuration
  dynamic "audit_log_config" {
    for_each = var.enable_audit_logging ? [1] : []
    content {
      datadog_api_key = var.datadog_api_key != "" ? var.datadog_api_key : null
      grafana_endpoint = var.grafana_endpoint != "" ? var.grafana_endpoint : null
      grafana_user     = var.grafana_user != "" ? var.grafana_user : null
      grafana_password = var.grafana_password != "" ? var.grafana_password : null
    }
  }

  # Major version upgrade configuration
  major_version_upgrade_config {
    upgrade_type            = var.upgrade_type
    maintenance_window_day  = var.maintenance_window_day
    maintenance_window_time = var.maintenance_window_time
  }

  # Timeouts for long-running operations
  timeouts {
    create = "30m"
    update = "20m"
    delete = "30m"
  }

  # Lifecycle management
  lifecycle {
    prevent_destroy = var.prevent_destroy
    ignore_changes = [
      audit_log_config[0].datadog_api_key,
      audit_log_config[0].grafana_password
    ]
  }

  depends_on = [hcp_hvn.main]
  tags = local.module_tags
}

# HCP Vault Admin Token with enhanced security
resource "hcp_vault_cluster_admin_token" "main" {
  cluster_id = hcp_vault_cluster.main.cluster_id

  timeouts {
    create = "5m"
    delete = "5m"
  }

  lifecycle {
    prevent_destroy = var.prevent_destroy
    replace_triggered_by = [hcp_vault_cluster.main]
  }

  depends_on = [hcp_vault_cluster.main]
  tags = local.module_tags
}

# Outputs for use by other modules
output "vault_cluster_id" {
  description = "HCP Vault cluster ID"
  value       = hcp_vault_cluster.main.cluster_id
}

output "vault_public_endpoint" {
  description = "HCP Vault public endpoint URL"
  value       = hcp_vault_cluster.main.vault_public_endpoint_url
  sensitive   = true
}

output "vault_private_endpoint" {
  description = "HCP Vault private endpoint URL"
  value       = hcp_vault_cluster.main.vault_private_endpoint_url
  sensitive   = true
}

output "vault_admin_token" {
  description = "HCP Vault admin token"
  value       = hcp_vault_cluster_admin_token.main.token
  sensitive   = true
}

output "hvn_id" {
  description = "HCP HVN ID"
  value       = hcp_hvn.main.hvn_id
}

output "hvn_cidr_block" {
  description = "HCP HVN CIDR block"
  value       = hcp_hvn.main.cidr_block
}