# Comprehensive HCP Vault Secret Engine Examples
# This file contains real-world examples for KV v2, Database, PKI, and Transit secret engines

# ============================================================================
# KV v2 Secret Engine - Static Secrets Management
# ============================================================================

# Enable and configure KV v2 secret engine
resource "vault_mount" "kv_v2" {
  path        = "secret"
  type        = "kv"
  options     = { version = "2" }
  description = "KV Version 2 secret engine for static secrets"
}

# Example: Application Configuration Secrets
resource "vault_kv_secret_v2" "app_config" {
  mount               = vault_mount.kv_v2.path
  name                = "myapp/config"
  cas                 = 1
  delete_all_versions = true

  data_json = jsonencode({
    database_url      = "postgresql://user:pass@db.example.com:5432/myapp"
    redis_url         = "redis://cache.example.com:6379"
    api_key           = "sk-1234567890abcdef"
    jwt_secret        = "super-secret-jwt-key-change-in-production"
    smtp_server      = "smtp.gmail.com"
    smtp_port         = "587"
    smtp_username     = "noreply@example.com"
    smtp_password     = "app-specific-password"
    log_level         = "info"
    feature_flags     = jsonencode({
      new_ui      = true
      analytics   = false
      beta_features = true
    })
    external_apis = jsonencode({
      stripe = {
        publishable_key = "pk_test_1234567890"
        secret_key      = "sk_test_1234567890"
      }
      sendgrid = {
        api_key = "SG.1234567890abcdef"
      }
    })
  })

  custom_metadata {
    max_versions = 10
    delete_version_after = "0s"  # Keep all versions
    data = {
      environment = "production"
      owner       = "platform-team"
      last_updated = timestamp()
      compliance  = "pci-dss"
    }
  }
}

# Example: Environment-Specific Secrets
resource "vault_kv_secret_v2" "env_secrets" {
  for_each = {
    development = {
      db_password = "dev-password-123"
      api_key     = "dev-api-key-456"
    }
    staging = {
      db_password = "staging-password-789"
      api_key     = "staging-api-key-012"
    }
    production = {
      db_password = "prod-password-345"
      api_key     = "prod-api-key-678"
    }
  }

  mount = vault_mount.kv_v2.path
  name  = "environments/${each.key}"

  data_json = jsonencode({
    database = {
      password = each.value.db_password
      host     = "db-${each.key}.example.com"
      port     = 5432
    }
    apis = {
      primary_key   = each.value.api_key
      secondary_key = "${each.value.api_key}-secondary"
    }
  })

  custom_metadata {
    data = {
      environment = each.key
      created_by  = "terraform"
      purpose     = "environment-configuration"
    }
  }
}

# ============================================================================
# Database Secret Engine - Dynamic Credentials
# ============================================================================

# Enable database secret engine
resource "vault_mount" "database" {
  path        = "database"
  type        = "database"
  description = "Database secret engine for dynamic credentials"
}

# PostgreSQL Database Connection
resource "vault_database_secret_backend_connection" "postgresql" {
  backend       = vault_mount.database.path
  name          = "postgresql-prod"
  allowed_roles = ["readonly", "readwrite", "admin", "migration"]

  postgresql {
    connection_url = "postgresql://{{username}}:{{password}}@prod-db.cluster-xyz.us-east-1.rds.amazonaws.com:5432/myapp_prod?sslmode=require"
    username       = var.db_username
    password       = var.db_password
  }

  # Enable rotation
  rotate = true
}

# Read-only Role for Application Access
resource "vault_database_secret_backend_role" "readonly" {
  backend             = vault_mount.database.path
  name                = "readonly"
  db_name             = vault_database_secret_backend_connection.postgresql.name
  creation_statements = [
    "CREATE ROLE \"{{name}}\" WITH LOGIN PASSWORD '{{password}}' VALID UNTIL '{{expiration}}';",
    "GRANT CONNECT ON DATABASE myapp_prod TO \"{{name}}\";",
    "GRANT USAGE ON SCHEMA public TO \"{{name}}\";",
    "GRANT SELECT ON ALL TABLES IN SCHEMA public TO \"{{name}}\";",
    "GRANT SELECT ON ALL SEQUENCES IN SCHEMA public TO \"{{name}}\";",
    "ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT SELECT ON TABLES TO \"{{name}}\";",
    "ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT SELECT ON SEQUENCES TO \"{{name}}\";"
  ]
  default_ttl         = 3600    # 1 hour
  max_ttl             = 86400   # 24 hours
  renew_statements    = []
  revocation_statements = [
    "REVOKE ALL PRIVILEGES ON ALL TABLES IN SCHEMA public FROM \"{{name}}\";",
    "REVOKE ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA public FROM \"{{name}}\";",
    "REVOKE CONNECT ON DATABASE myapp_prod FROM \"{{name}}\";",
    "DROP ROLE IF EXISTS \"{{name}}\";"
  ]
}

# Read-Write Role for Application Services
resource "vault_database_secret_backend_role" "readwrite" {
  backend             = vault_mount.database.path
  name                = "readwrite"
  db_name             = vault_database_secret_backend_connection.postgresql.name
  creation_statements = [
    "CREATE ROLE \"{{name}}\" WITH LOGIN PASSWORD '{{password}}' VALID UNTIL '{{expiration}}';",
    "GRANT CONNECT ON DATABASE myapp_prod TO \"{{name}}\";",
    "GRANT USAGE ON SCHEMA public TO \"{{name}}\";",
    "GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO \"{{name}}\";",
    "GRANT USAGE ON ALL SEQUENCES IN SCHEMA public TO \"{{name}}\";",
    "ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO \"{{name}}\";",
    "ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT USAGE ON SEQUENCES TO \"{{name}}\";"
  ]
  default_ttl         = 1800  # 30 minutes
  max_ttl             = 3600  # 1 hour
}

# Admin Role for Database Migrations
resource "vault_database_secret_backend_role" "migration" {
  backend             = vault_mount.database.path
  name                = "migration"
  db_name             = vault_database_secret_backend_connection.postgresql.name
  creation_statements = [
    "CREATE ROLE \"{{name}}\" WITH LOGIN PASSWORD '{{password}}' VALID UNTIL '{{expiration}}' SUPERUSER;",
    "GRANT ALL PRIVILEGES ON DATABASE myapp_prod TO \"{{name}}\";",
    "GRANT ALL PRIVILEGES ON SCHEMA public TO \"{{name}}\";",
    "GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA public TO \"{{name}}\";",
    "GRANT ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA public TO \"{{name}}\";"
  ]
  default_ttl         = 900   # 15 minutes
  max_ttl             = 1800  # 30 minutes
}

# MySQL Database Connection (Alternative)
resource "vault_database_secret_backend_connection" "mysql" {
  count = var.db_engine == "mysql" ? 1 : 0

  backend       = vault_mount.database.path
  name          = "mysql-prod"
  allowed_roles = ["app-user", "admin-user"]

  mysql {
    connection_url = "{{username}}:{{password}}@tcp(prod-db.cluster-xyz.us-east-1.rds.amazonaws.com:3306)/myapp_prod?tls=skip-verify"
    username       = var.db_username
    password       = var.db_password
  }
}

# ============================================================================
# PKI Secret Engine - Certificate Management
# ============================================================================

# Enable PKI secret engine
resource "vault_mount" "pki" {
  path        = "pki"
  type        = "pki"
  description = "PKI secret engine for certificate management"
}

# Configure PKI Root Certificate
resource "vault_pki_secret_backend_root_cert" "this" {
  backend = vault_mount.pki.path
  type    = "internal"

  common_name  = "vault-ca.example.com"
  ttl          = 315360000  # 10 years
  key_type     = "rsa"
  key_bits     = 4096

  organization       = "Example Corp"
  organizational_unit = "IT Security"
  country            = "US"
  locality           = "New York"
  province           = "NY"

  # Subject Alternative Names
  alt_names = [
    "vault-ca.example.com",
    "vault-ca.internal.example.com"
  ]

  # IP SANs
  ip_sans = ["10.0.0.1"]
}

# Configure Certificate Revocation List (CRL)
resource "vault_pki_secret_backend_config_urls" "this" {
  backend = vault_mount.pki.path

  issuing_certificates = [
    "https://vault.example.com/v1/pki/ca",
    "https://vault.example.com/v1/pki/ca_chain"
  ]

  crl_distribution_points = [
    "https://vault.example.com/v1/pki/crl"
  ]

  ocsp_servers = [
    "https://vault.example.com/v1/pki/ocsp"
  ]
}

# Server Certificate Role (for web servers, load balancers)
resource "vault_pki_secret_backend_role" "server" {
  backend          = vault_mount.pki.path
  name             = "server"
  ttl              = 2592000  # 30 days
  max_ttl          = 7776000  # 90 days
  allow_localhost  = false
  allowed_domains  = ["example.com", "internal.example.com"]
  allow_bare_domains = false
  allow_subdomains   = true
  allow_glob_domains = false

  # Key usage and extended key usage
  key_usage = [
    "DigitalSignature",
    "KeyAgreement",
    "KeyEncipherment"
  ]

  ext_key_usage = [
    "ServerAuth",
    "ClientAuth"
  ]

  # Organization details
  organization       = ["Example Corp"]
  organizational_unit = ["IT Operations"]
  country            = ["US"]
  locality           = ["New York"]
  province           = ["NY"]

  # Policy identifiers (for compliance)
  policy_identifiers = [
    "1.3.6.1.4.1.12345.1.2.3"
  ]
}

# Client Certificate Role (for mutual TLS)
resource "vault_pki_secret_backend_role" "client" {
  backend          = vault_mount.pki.path
  name             = "client"
  ttl              = 86400   # 24 hours
  max_ttl          = 604800  # 7 days
  allow_localhost  = false
  allowed_domains  = ["example.com"]
  allow_bare_domains = false
  allow_subdomains   = true

  key_usage = [
    "DigitalSignature",
    "KeyAgreement"
  ]

  ext_key_usage = [
    "ClientAuth"
  ]

  organization       = ["Example Corp"]
  organizational_unit = ["Application Services"]
  country            = ["US"]
}

# API Certificate Role (for service-to-service communication)
resource "vault_pki_secret_backend_role" "api" {
  backend          = vault_mount.pki.path
  name             = "api"
  ttl              = 3600    # 1 hour
  max_ttl          = 86400   # 24 hours
  allow_localhost  = true
  allowed_domains  = ["api.example.com", "internal.example.com"]
  allow_bare_domains = true
  allow_subdomains   = true

  key_usage = [
    "DigitalSignature",
    "KeyAgreement",
    "KeyEncipherment"
  ]

  ext_key_usage = [
    "ServerAuth",
    "ClientAuth"
  ]
}

# ============================================================================
# Transit Secret Engine - Encryption as a Service
# ============================================================================

# Enable transit secret engine
resource "vault_mount" "transit" {
  path        = "transit"
  type        = "transit"
  description = "Transit secret engine for encryption as a service"
}

# Main encryption key
resource "vault_transit_secret_backend_key" "main" {
  backend = vault_mount.transit.path
  name    = "main-key"
  type    = "aes256-gcm96"

  # Key configuration
  deletion_allowed = false
  exportable       = false
  allow_plaintext_backup = false

  # Auto rotation
  auto_rotate_period = 2592000  # 30 days
}

# Backup encryption key
resource "vault_transit_secret_backend_key" "backup" {
  backend = vault_mount.transit.path
  name    = "backup-key"
  type    = "aes256-gcm96"

  deletion_allowed = true
  exportable       = false
  allow_plaintext_backup = true

  auto_rotate_period = 7776000  # 90 days
}

# Data encryption key (for application data)
resource "vault_transit_secret_backend_key" "data" {
  backend = vault_mount.transit.path
  name    = "data-key"
  type    = "aes256-gcm96"

  deletion_allowed = true
  exportable       = false
  allow_plaintext_backup = false

  auto_rotate_period = 604800  # 7 days
}

# ============================================================================
# Real-World Application Examples
# ============================================================================

# Example 1: E-commerce Application Secrets
resource "vault_kv_secret_v2" "ecommerce_config" {
  mount = vault_mount.kv_v2.path
  name  = "ecommerce/prod/config"

  data_json = jsonencode({
    payment_gateway = {
      stripe_public_key = "pk_live_1234567890abcdef"
      stripe_secret_key = "sk_live_1234567890abcdef"
      paypal_client_id  = "paypal_client_id_here"
      paypal_secret     = "paypal_secret_here"
    }
    database = {
      host     = "prod-db.cluster-xyz.us-east-1.rds.amazonaws.com"
      port     = 5432
      database = "ecommerce_prod"
      ssl_mode = "require"
    }
    redis = {
      host     = "prod-redis.cluster-xyz.us-east-1.rds.amazonaws.com"
      port     = 6379
      password = "redis-prod-password-123"
    }
    email = {
      smtp_host     = "email-smtp.us-east-1.amazonaws.com"
      smtp_port     = 587
      smtp_username = "AKIA1234567890ABCDEF"
      smtp_password = "smtp-password-here"
      from_address  = "noreply@ecommerce.com"
    }
    cdn = {
      cloudfront_distribution_id = "E1234567890ABC"
      cloudfront_access_key_id   = "cloudfront-access-key"
      cloudfront_private_key     = "cloudfront-private-key"
    }
  })

  custom_metadata {
    data = {
      application = "ecommerce"
      environment = "production"
      owner       = "ecommerce-team"
      compliance  = "pci-dss"
      last_rotated = timestamp()
    }
  }
}

# Example 2: Healthcare Application (HIPAA Compliant)
resource "vault_kv_secret_v2" "healthcare_config" {
  mount = vault_mount.kv_v2.path
  name  = "healthcare/prod/config"

  data_json = jsonencode({
    database = {
      host     = "prod-db.cluster-xyz.us-east-1.rds.amazonaws.com"
      port     = 5432
      database = "healthcare_prod"
      ssl_mode = "require"
    }
    hipaa_compliance = {
      audit_enabled     = true
      encryption_level  = "fips-140-2"
      retention_period  = "7-years"
      access_logging    = true
    }
    integrations = {
      epic = {
        client_id     = "epic-client-id"
        client_secret = "epic-client-secret"
        base_url      = "https://epic-api.example.com"
      }
      cerner = {
        api_key       = "cerner-api-key"
        secret_key    = "cerner-secret-key"
        base_url      = "https://cerner-api.example.com"
      }
    }
    notifications = {
      slack_webhook = "https://hooks.slack.com/services/T00000000/B00000000/XXXXXXXXXXXXXXXXXXXXXXXX"
      pager_duty_key = "pagerduty-integration-key"
    }
  })

  custom_metadata {
    data = {
      application = "healthcare"
      environment = "production"
      compliance  = "hipaa"
      data_classification = "phi"
      owner       = "healthcare-team"
    }
  }
}

# Example 3: Financial Services Application
resource "vault_kv_secret_v2" "finance_config" {
  mount = vault_mount.kv_v2.path
  name  = "finance/prod/config"

  data_json = jsonencode({
    database = {
      host     = "prod-db.cluster-xyz.us-east-1.rds.amazonaws.com"
      port     = 5432
      database = "finance_prod"
      ssl_mode = "require"
    }
    compliance = {
      soc2_enabled     = true
      audit_enabled    = true
      encryption_level = "fips-140-2"
      retention_period = "7-years"
    }
    integrations = {
      plaid = {
        client_id     = "plaid-client-id"
        secret_key    = "plaid-secret-key"
        environment   = "production"
      }
      stripe = {
        publishable_key = "pk_live_1234567890abcdef"
        secret_key      = "sk_live_1234567890abcdef"
        webhook_secret  = "whsec_webhook_secret_here"
      }
      coinbase = {
        api_key        = "coinbase-api-key"
        api_secret     = "coinbase-api-secret"
        passphrase     = "coinbase-passphrase"
      }
    }
    monitoring = {
      datadog_api_key = "datadog-api-key-here"
      new_relic_key   = "new-relic-license-key"
    }
  })

  custom_metadata {
    data = {
      application = "finance"
      environment = "production"
      compliance  = "soc2-pci-dss"
      data_classification = "financial"
      owner       = "finance-team"
    }
  }
}

# ============================================================================
# Usage Examples and Documentation
# ============================================================================

# Example: Generate database credentials for application
resource "vault_policy" "app_database_access" {
  name = "app-database-access"

  policy = <<EOT
path "database/creds/readwrite" {
  capabilities = ["read"]
}

path "database/creds/readonly" {
  capabilities = ["read"]
}

path "secret/data/myapp/config" {
  capabilities = ["read"]
}
EOT
}

# Example: Generate certificates for web servers
resource "vault_policy" "web_server_certs" {
  name = "web-server-certs"

  policy = <<EOT
path "pki_int/issue/server" {
  capabilities = ["create", "update"]
}

path "pki/cert/ca" {
  capabilities = ["read"]
}

path "pki/crl" {
  capabilities = ["read"]
}
EOT
}

# Example: Encrypt sensitive data
resource "vault_policy" "data_encryption" {
  name = "data-encryption"

  policy = <<EOT
path "transit/encrypt/main-key" {
  capabilities = ["update"]
}

path "transit/decrypt/main-key" {
  capabilities = ["update"]
}

path "transit/rewrap/main-key" {
  capabilities = ["update"]
}
EOT
}

# Example: Backup encryption
resource "vault_policy" "backup_encryption" {
  name = "backup-encryption"

  policy = <<EOT
path "transit/encrypt/backup-key" {
  capabilities = ["update"]
}

path "transit/decrypt/backup-key" {
  capabilities = ["update"]
}

path "transit/backup/backup-key" {
  capabilities = ["read"]
}
EOT
}