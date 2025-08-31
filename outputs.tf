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

output "vault_namespace" {
  description = "Vault namespace"
  value       = var.vault_namespace
}

output "hvn_id" {
  description = "HCP HVN ID"
  value       = hcp_hvn.main.hvn_id
}

output "vpc_id" {
  description = "AWS VPC ID"
  value       = module.vpc.vpc_id
}

output "private_subnets" {
  description = "Private subnet IDs"
  value       = module.vpc.private_subnets
}

output "public_subnets" {
  description = "Public subnet IDs"
  value       = module.vpc.public_subnets
}

output "load_balancer_dns_name" {
  description = "Load balancer DNS name"
  value       = module.load_balancer.alb_dns_name
}

output "vault_admin_token" {
  description = "HCP Vault admin token"
  value       = hcp_vault_cluster_admin_token.main.token
  sensitive   = true
}

output "monitoring_dashboard_url" {
  description = "Monitoring dashboard URL"
  value       = module.monitoring.dashboard_url
}

output "kms_key_arn" {
  description = "KMS key ARN for encryption"
  value       = module.monitoring.kms_key_arn
}

output "cloudtrail_bucket" {
  description = "CloudTrail S3 bucket for audit logs"
  value       = module.monitoring.cloudtrail_bucket
}

output "log_group_name" {
  description = "CloudWatch log group for Vault logs"
  value       = module.monitoring.log_group_name
}