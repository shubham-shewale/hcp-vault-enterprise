# Security Hardening Variables
variable "enable_security_hub" {
  description = "Enable AWS Security Hub integration"
  type        = bool
  default     = true
}

variable "enable_guardduty" {
  description = "Enable AWS GuardDuty for threat detection"
  type        = bool
  default     = true
}

variable "enable_waf" {
  description = "Enable WAF rules for enhanced security"
  type        = bool
  default     = true
}

variable "security_alarm_sns_topic_arn" {
  description = "SNS topic ARN for security alerts (leave empty to create new topic)"
  type        = string
  default     = ""
}

variable "owner" {
  description = "Owner of the infrastructure for tagging"
  type        = string
  default     = ""
}

variable "cost_center" {
  description = "Cost center for billing and tagging"
  type        = string
  default     = ""
}

variable "db_credentials_secret_id" {
  description = "AWS Secrets Manager secret ID for database credentials"
  type        = string
  default     = ""
}

# Enhanced validation for critical variables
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

variable "aws_region" {
  description = "AWS region for deployment"
  type        = string
  default     = "us-east-1"

  validation {
    condition     = can(regex("^[a-z]{2}-[a-z]+-\\d$", var.aws_region))
    error_message = "AWS region must be in format: xx-xxxxx-x (e.g., us-east-1)"
  }
}

variable "vault_tier" {
  description = "HCP Vault cluster tier"
  type        = string
  default     = "standard"

  validation {
    condition     = contains(["starter", "standard", "plus"], var.vault_tier)
    error_message = "Vault tier must be one of: starter, standard, plus"
  }
}

variable "vpc_cidr_block" {
  description = "CIDR block for the VPC"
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

variable "log_retention_days" {
  description = "Number of days to retain audit logs"
  type        = number
  default     = 365

  validation {
    condition     = contains([1, 3, 5, 7, 14, 30, 60, 90, 120, 150, 180, 365, 400, 545, 731, 1827, 3653], var.log_retention_days)
    error_message = "Log retention days must be a valid CloudWatch Logs retention period"
  }
}

variable "db_port" {
  description = "Database port number"
  type        = number
  default     = 5432

  validation {
    condition     = var.db_port > 0 && var.db_port <= 65535
    error_message = "Database port must be between 1 and 65535"
  }
}