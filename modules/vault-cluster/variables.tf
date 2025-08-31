variable "environment" {
  description = "Environment name"
  type        = string
  default     = "production"
}

variable "cluster_id" {
  description = "Unique identifier for the HCP Vault cluster"
  type        = string
}

variable "hvn_id" {
  description = "Unique identifier for the HCP HVN"
  type        = string
}

variable "aws_region" {
  description = "AWS region for deployment"
  type        = string
}

variable "hvn_cidr_block" {
  description = "CIDR block for the HCP HVN"
  type        = string
  default     = "172.25.16.0/20"
}

variable "vault_tier" {
  description = "HCP Vault cluster tier"
  type        = string
  default     = "standard"
}

variable "enable_public_endpoint" {
  description = "Enable public endpoint for HCP Vault"
  type        = bool
  default     = true
}

variable "enable_audit_logging" {
  description = "Enable audit logging for HCP Vault"
  type        = bool
  default     = true
}

variable "datadog_api_key" {
  description = "Datadog API key for audit logging"
  type        = string
  sensitive   = true
  default     = ""
}

variable "grafana_endpoint" {
  description = "Grafana endpoint for audit logging"
  type        = string
  default     = ""
}

variable "grafana_user" {
  description = "Grafana username"
  type        = string
  default     = ""
}

variable "grafana_password" {
  description = "Grafana password"
  type        = string
  sensitive   = true
  default     = ""
}

variable "upgrade_type" {
  description = "Upgrade type for HCP Vault (AUTOMATIC or MANUAL)"
  type        = string
  default     = "AUTOMATIC"
}

variable "maintenance_window_day" {
  description = "Maintenance window day"
  type        = string
  default     = "SUNDAY"
}

variable "maintenance_window_time" {
  description = "Maintenance window time (HH:MM format)"
  type        = string
  default     = "02:00"
}

variable "prevent_destroy" {
  description = "Prevent destruction of critical resources"
  type        = bool
  default     = true
}

variable "tags" {
  description = "Tags to apply to resources"
  type        = map(string)
  default     = {}
}