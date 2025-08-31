variable "aws_region" {
  description = "AWS region for deployment"
  type        = string
  default     = "us-east-1"

  validation {
    condition     = can(regex("^[a-z]{2}-[a-z]+-\\d$", var.aws_region))
    error_message = "AWS region must be in format: xx-xxxxx-x (e.g., us-east-1)"
  }
}

variable "aws_web_identity_token_file" {
  description = "Path to AWS web identity token file for OIDC authentication"
  type        = string
  default     = ""
}

variable "aws_role_arn" {
  description = "AWS IAM role ARN for Terraform execution"
  type        = string
  default     = ""
}

variable "cluster_id" {
  description = "Unique identifier for the HCP Vault cluster"
  type        = string
  default     = "hcp-vault-enterprise"

  validation {
    condition     = can(regex("^[a-z0-9-]+$", var.cluster_id))
    error_message = "Cluster ID must contain only lowercase letters, numbers, and hyphens"
  }

  validation {
    condition     = length(var.cluster_id) >= 3 && length(var.cluster_id) <= 36
    error_message = "Cluster ID must be between 3 and 36 characters"
  }
}

variable "hvn_id" {
  description = "Unique identifier for the HCP HVN"
  type        = string
  default     = "hcp-vault-hvn"
}

variable "vault_tier" {
  description = "HCP Vault cluster tier (starter, standard, plus)"
  type        = string
  default     = "standard"
  validation {
    condition     = contains(["starter", "standard", "plus"], var.vault_tier)
    error_message = "Vault tier must be one of: starter, standard, plus"
  }
}

variable "hvn_cidr_block" {
  description = "CIDR block for the HCP HVN"
  type        = string
  default     = "172.25.16.0/20"
}

variable "vpc_cidr_block" {
  description = "CIDR block for the AWS VPC"
  type        = string
  default     = "10.0.0.0/16"

  validation {
    condition     = can(cidrhost(var.vpc_cidr_block, 0))
    error_message = "VPC CIDR block must be a valid CIDR notation"
  }

  validation {
    condition     = tonumber(split("/", var.vpc_cidr_block)[1]) <= 24
    error_message = "VPC CIDR block must be /24 or larger (smaller network)"
  }
}

variable "availability_zones" {
  description = "List of availability zones"
  type        = list(string)
  default     = ["us-east-1a", "us-east-1b", "us-east-1c"]
}

variable "private_subnets" {
  description = "List of private subnet CIDRs"
  type        = list(string)
  default     = ["10.0.1.0/24", "10.0.2.0/24", "10.0.3.0/24"]
}

variable "public_subnets" {
  description = "List of public subnet CIDRs"
  type        = list(string)
  default     = ["10.0.101.0/24", "10.0.102.0/24", "10.0.103.0/24"]
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "production"
}

variable "vault_namespace" {
  description = "Vault namespace for multi-tenancy"
  type        = string
  default     = "admin"
}

# Monitoring variables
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

# PCI-DSS compliance variables
variable "enable_pci_dss" {
  description = "Enable PCI-DSS compliance features"
  type        = bool
  default     = true
}

variable "log_retention_days" {
  description = "Number of days to retain audit logs"
  type        = number
  default     = 365
}

variable "enable_encryption_in_transit" {
  description = "Enable encryption in transit"
  type        = bool
  default     = true
}

variable "enable_encryption_at_rest" {
  description = "Enable encryption at rest"
  type        = bool
  default     = true
}

# Multi-region variables
variable "secondary_region" {
  description = "Secondary AWS region for HA"
  type        = string
  default     = "eu-west-1"
}

variable "enable_multi_region" {
  description = "Enable multi-region deployment"
  type        = bool
  default     = true
}

# Database integration variables
variable "db_engine" {
  description = "Database engine for dynamic credentials"
  type        = string
  default     = "postgresql"
}

variable "db_host" {
  description = "Database host"
  type        = string
  default     = ""
}

variable "db_port" {
  description = "Database port"
  type        = number
  default     = 5432
}

variable "db_username" {
  description = "Database admin username"
  type        = string
  default     = ""
}

variable "db_password" {
  description = "Database admin password"
  type        = string
  sensitive   = true
  default     = ""
}

# Kubernetes integration variables
variable "kubernetes_host" {
  description = "Kubernetes cluster endpoint"
  type        = string
  default     = ""
}

variable "kubernetes_cluster_ca_certificate" {
  description = "Kubernetes cluster CA certificate"
  type        = string
  sensitive   = true
  default     = ""
}

variable "kubernetes_client_certificate" {
  description = "Kubernetes client certificate"
  type        = string
  sensitive   = true
  default     = ""
}

variable "kubernetes_client_key" {
  description = "Kubernetes client key"
  type        = string
  sensitive   = true
  default     = ""
}

# Vault Configuration Variables
variable "db_name" {
  description = "Database name for dynamic credentials"
  type        = string
  default     = "vault"
}

variable "aws_access_key" {
  description = "AWS access key for Vault AWS auth"
  type        = string
  sensitive   = true
  default     = ""
}

variable "aws_secret_key" {
  description = "AWS secret key for Vault AWS auth"
  type        = string
  sensitive   = true
  default     = ""
}

variable "ldap_url" {
  description = "LDAP server URL"
  type        = string
  default     = ""
}

variable "ldap_binddn" {
  description = "LDAP bind DN"
  type        = string
  default     = ""
}

variable "ldap_bindpass" {
  description = "LDAP bind password"
  type        = string
  sensitive   = true
  default     = ""
}

variable "ldap_userdn" {
  description = "LDAP user DN"
  type        = string
  default     = ""
}

variable "ldap_userattr" {
  description = "LDAP user attribute"
  type        = string
  default     = "cn"
}

variable "ldap_groupdn" {
  description = "LDAP group DN"
  type        = string
  default     = ""
}

variable "ldap_groupattr" {
  description = "LDAP group attribute"
  type        = string
  default     = "memberOf"
}

variable "ldap_certificate" {
  description = "LDAP certificate"
  type        = string
  default     = ""
}

variable "admin_iam_arns" {
  description = "List of IAM ARNs for admin access"
  type        = list(string)
  default     = []
}

variable "developer_iam_arns" {
  description = "List of IAM ARNs for developer access"
  type        = list(string)
  default     = []
}

variable "kubernetes_namespaces" {
  description = "List of Kubernetes namespaces for auth"
  type        = list(string)
  default     = ["default"]
}

variable "ldap_admin_group" {
  description = "LDAP admin group name"
  type        = string
  default     = "vault-admins"
}

variable "ldap_developer_group" {
  description = "LDAP developer group name"
  type        = string
  default     = "vault-developers"
}

# Additional variables for enhanced provider configuration
variable "owner" {
  description = "Owner of the infrastructure"
  type        = string
  default     = "platform-team"
}

variable "cost_center" {
  description = "Cost center for billing"
  type        = string
  default     = "security"
}

variable "backup_schedule" {
  description = "Backup schedule for resources"
  type        = string
  default     = "daily"
}

# HCP Vault specific variables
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

variable "upgrade_type" {
  description = "Upgrade type for HCP Vault (AUTOMATIC or MANUAL)"
  type        = string
  default     = "AUTOMATIC"
  validation {
    condition     = contains(["AUTOMATIC", "MANUAL"], var.upgrade_type)
    error_message = "Upgrade type must be either AUTOMATIC or MANUAL"
  }
}

variable "maintenance_window_day" {
  description = "Maintenance window day"
  type        = string
  default     = "SUNDAY"
  validation {
    condition = contains([
      "SUNDAY", "MONDAY", "TUESDAY", "WEDNESDAY",
      "THURSDAY", "FRIDAY", "SATURDAY"
    ], var.maintenance_window_day)
    error_message = "Maintenance window day must be a valid day of the week"
  }
}

variable "maintenance_window_time" {
  description = "Maintenance window time (HH:MM format)"
  type        = string
  default     = "02:00"
  validation {
    condition     = can(regex("^([01]?[0-9]|2[0-3]):[0-5][0-9]$", var.maintenance_window_time))
    error_message = "Maintenance window time must be in HH:MM format"
  }
}

variable "prevent_destroy" {
  description = "Prevent destruction of critical resources"
  type        = bool
  default     = true
}

# VPC specific variables
variable "enable_nat_gateway" {
  description = "Enable NAT gateway for private subnets"
  type        = bool
  default     = true
}

variable "single_nat_gateway" {
  description = "Use single NAT gateway instead of one per AZ"
  type        = bool
  default     = false
}

variable "enable_dns_hostnames" {
  description = "Enable DNS hostnames in VPC"
  type        = bool
  default     = true
}

variable "enable_dns_support" {
  description = "Enable DNS support in VPC"
  type        = bool
  default     = true
}

# Load balancer specific variables
variable "certificate_arn" {
  description = "ARN of the SSL certificate for ALB"
  type        = string
  default     = ""
}

variable "ssl_policy" {
  description = "SSL policy for HTTPS listener"
  type        = string
  default     = "ELBSecurityPolicy-TLS-1-2-2017-01"
}

variable "rate_limit" {
  description = "Rate limit for WAF (requests per 5 minutes)"
  type        = number
  default     = 2000
}

variable "enable_monitoring" {
  description = "Enable monitoring and alerting"
  type        = bool
  default     = true
}

# Auto scaling variables
variable "desired_capacity" {
  description = "Desired number of Vault agent instances"
  type        = number
  default     = 3
}

variable "max_size" {
  description = "Maximum number of Vault agent instances"
  type        = number
  default     = 10
}

variable "min_size" {
  description = "Minimum number of Vault agent instances"
  type        = number
  default     = 2
}

variable "instance_type" {
  description = "EC2 instance type for Vault agents"
  type        = string
  default     = "t3.medium"
}