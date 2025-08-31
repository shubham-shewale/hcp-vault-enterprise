# Input validation for critical variables
locals {
  # Validate CIDR blocks
  vpc_cidr_validation = can(cidrhost(var.vpc_cidr_block, 0))
  hvn_cidr_validation = can(cidrhost(var.hvn_cidr_block, 0))

  # Validate subnet configurations
  subnet_count_validation = length(var.private_subnets) == length(var.public_subnets)

  # Validate database configuration
  db_config_validation = var.db_host != "" ? (
    var.db_username != "" && var.db_password != ""
  ) : true

  # Validate certificate configuration
  cert_validation = var.enable_public_endpoint ? (
    var.certificate_arn != ""
  ) : true
}

# Validation checks
resource "null_resource" "validation_checks" {
  lifecycle {
    precondition {
      condition     = local.vpc_cidr_validation
      error_message = "vpc_cidr_block must be a valid CIDR block"
    }

    precondition {
      condition     = local.hvn_cidr_validation
      error_message = "hvn_cidr_block must be a valid CIDR block"
    }

    precondition {
      condition     = local.subnet_count_validation
      error_message = "private_subnets and public_subnets must have the same number of elements"
    }

    precondition {
      condition     = local.db_config_validation
      error_message = "When db_host is provided, db_username and db_password must also be provided"
    }

    precondition {
      condition     = local.cert_validation
      error_message = "When enable_public_endpoint is true, certificate_arn must be provided"
    }

    precondition {
      condition     = contains(["us-east-1", "us-west-2", "eu-west-1", "eu-central-1"], var.aws_region)
      error_message = "aws_region must be one of: us-east-1, us-west-2, eu-west-1, eu-central-1"
    }
  }
}

# Additional validation for PCI-DSS compliance
resource "null_resource" "pci_dss_validation" {
  count = var.enable_pci_dss ? 1 : 0

  lifecycle {
    precondition {
      condition     = var.enable_encryption_in_transit
      error_message = "PCI-DSS compliance requires encryption in transit to be enabled"
    }

    precondition {
      condition     = var.enable_encryption_at_rest
      error_message = "PCI-DSS compliance requires encryption at rest to be enabled"
    }

    precondition {
      condition     = var.log_retention_days >= 365
      error_message = "PCI-DSS compliance requires audit logs to be retained for at least 365 days"
    }
  }
}