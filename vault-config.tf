# Vault Secret Engines Configuration with enhanced error handling
resource "vault_mount" "kv" {
  path        = "secret"
  type        = "kv"
  options     = { version = "2" }
  description = "KV Version 2 secret engine mount"

  # Add timeouts for long-running operations
  timeouts {
    create = "5m"
    update = "3m"
    delete = "5m"
  }

  # Prevent accidental deletion of critical secret engine
  lifecycle {
    prevent_destroy = true
  }

  depends_on = [hcp_vault_cluster.main]
}

resource "vault_mount" "database" {
  path        = "database"
  type        = "database"
  description = "Database secret engine mount"

  lifecycle {
    prevent_destroy = true
  }

  depends_on = [hcp_vault_cluster.main]
}

resource "vault_mount" "pki" {
  path        = "pki"
  type        = "pki"
  description = "PKI secret engine mount"
}

resource "vault_mount" "transit" {
  path        = "transit"
  type        = "transit"
  description = "Transit secret engine mount"
}

# Database Secret Engine Configuration
# Use AWS Secrets Manager for secure credential storage
data "aws_secretsmanager_secret_version" "db_credentials" {
  count     = var.db_credentials_secret_id != "" ? 1 : 0
  secret_id = var.db_credentials_secret_id
}

locals {
  # Use Secrets Manager if available, otherwise fall back to variables (not recommended for production)
  db_credentials = var.db_credentials_secret_id != "" ? jsondecode(
    data.aws_secretsmanager_secret_version.db_credentials[0].secret_string
  ) : {
    username = var.db_username
    password = var.db_password
  }
}

resource "vault_database_secret_backend_connection" "postgresql" {
  count = var.db_host != "" ? 1 : 0

  backend       = vault_mount.database.path
  name          = "postgresql"
  allowed_roles = ["readonly", "readwrite", "admin"]

  postgresql {
    connection_url = "postgresql://{{username}}:{{password}}@${var.db_host}:${var.db_port}/${var.db_name}?sslmode=require"
    username       = local.db_credentials.username
    password       = local.db_credentials.password
  }

  # Add timeouts for database connection testing
  timeouts {
    create = "10m"
    update = "5m"
    delete = "5m"
  }

  # Add lifecycle to prevent accidental credential exposure
  lifecycle {
    ignore_changes = [
      postgresql[0].password,  # Ignore password changes to prevent exposure in state
    ]
  }

  depends_on = [vault_mount.database]
}

resource "vault_database_secret_backend_role" "readonly" {
  backend             = vault_mount.database.path
  name                = "readonly"
  db_name             = vault_database_secret_backend_connection.postgresql.name
  creation_statements = ["CREATE ROLE \"{{name}}\" WITH LOGIN PASSWORD '{{password}}' VALID UNTIL '{{expiration}}'; GRANT SELECT ON ALL TABLES IN SCHEMA public TO \"{{name}}\";"]
  default_ttl         = 3600
  max_ttl             = 86400
}

resource "vault_database_secret_backend_role" "readwrite" {
  backend             = vault_mount.database.path
  name                = "readwrite"
  db_name             = vault_database_secret_backend_connection.postgresql.name
  creation_statements = ["CREATE ROLE \"{{name}}\" WITH LOGIN PASSWORD '{{password}}' VALID UNTIL '{{expiration}}'; GRANT SELECT, INSERT, UPDATE ON ALL TABLES IN SCHEMA public TO \"{{name}}\";"]
  default_ttl         = 3600
  max_ttl             = 86400
}

# PKI Secret Engine Configuration
resource "vault_pki_secret_backend_root_cert" "this" {
  backend     = vault_mount.pki.path
  type        = "internal"
  common_name = "vault-ca.local"
  ttl         = 315360000 # 10 years
}

resource "vault_pki_secret_backend_role" "server" {
  backend          = vault_mount.pki.path
  name             = "server"
  allowed_domains  = ["local"]
  allow_subdomains = true
  max_ttl          = 2592000 # 30 days
}

resource "vault_pki_secret_backend_role" "client" {
  backend          = vault_mount.pki.path
  name             = "client"
  allowed_domains  = ["local"]
  allow_subdomains = true
  max_ttl          = 2592000 # 30 days
}

# Transit Secret Engine Configuration
resource "vault_transit_secret_backend_key" "this" {
  backend = vault_mount.transit.path
  name    = "vault-key"
  type    = "aes256-gcm96"
}

# Authentication Methods
resource "vault_auth_backend" "aws" {
  type = "aws"
  path = "aws"
}

resource "vault_aws_auth_backend_client" "this" {
  backend    = vault_auth_backend.aws.path
  access_key = var.aws_access_key
  secret_key = var.aws_secret_key
  region     = var.aws_region
}

resource "vault_auth_backend" "kubernetes" {
  type = "kubernetes"
  path = "kubernetes"
}

resource "vault_kubernetes_auth_backend_config" "this" {
  backend                = vault_auth_backend.kubernetes.path
  kubernetes_host        = var.kubernetes_host
  kubernetes_ca_cert     = var.kubernetes_cluster_ca_certificate
  token_reviewer_jwt     = var.kubernetes_client_certificate
  issuer                 = "https://kubernetes.default.svc.cluster.local"
}

resource "vault_auth_backend" "ldap" {
  type = "ldap"
  path = "ldap"
}

resource "vault_ldap_auth_backend" "this" {
  path           = vault_auth_backend.ldap.path
  url            = var.ldap_url
  binddn         = var.ldap_binddn
  bindpass       = var.ldap_bindpass
  userdn         = var.ldap_userdn
  userattr       = var.ldap_userattr
  groupdn        = var.ldap_groupdn
  groupattr      = var.ldap_groupattr
  certificate    = var.ldap_certificate
  insecure_tls   = false
  starttls       = true
}

# Policies
resource "vault_policy" "admin" {
  name = "admin"

  policy = <<EOT
path "*" {
  capabilities = ["create", "read", "update", "delete", "list", "sudo"]
}
EOT
}

resource "vault_policy" "developer" {
  name = "developer"

  policy = <<EOT
path "secret/data/*" {
  capabilities = ["create", "read", "update", "delete", "list"]
}

path "database/creds/*" {
  capabilities = ["read"]
}

path "transit/encrypt/vault-key" {
  capabilities = ["update"]
}

path "transit/decrypt/vault-key" {
  capabilities = ["update"]
}
EOT
}

resource "vault_policy" "readonly" {
  name = "readonly"

  policy = <<EOT
path "secret/data/*" {
  capabilities = ["read", "list"]
}

path "database/creds/readonly" {
  capabilities = ["read"]
}
EOT
}

# AWS Auth Backend Roles
resource "vault_aws_auth_backend_role" "admin" {
  backend                  = vault_auth_backend.aws.path
  role                     = "admin"
  auth_type                = "iam"
  bound_iam_principal_arns = var.admin_iam_arns
  token_ttl                = 3600
  token_max_ttl            = 86400
  token_policies           = [vault_policy.admin.name]
}

resource "vault_aws_auth_backend_role" "developer" {
  backend                  = vault_auth_backend.aws.path
  role                     = "developer"
  auth_type                = "iam"
  bound_iam_principal_arns = var.developer_iam_arns
  token_ttl                = 3600
  token_max_ttl            = 86400
  token_policies           = [vault_policy.developer.name]
}

# Kubernetes Auth Backend Roles
resource "vault_kubernetes_auth_backend_role" "app" {
  backend                          = vault_auth_backend.kubernetes.path
  role_name                        = "app"
  bound_service_account_names      = ["*"]
  bound_service_account_namespaces = var.kubernetes_namespaces
  token_ttl                        = 3600
  token_max_ttl                    = 86400
  token_policies                   = [vault_policy.developer.name]
}

# LDAP Auth Backend Groups
resource "vault_ldap_auth_backend_group" "admins" {
  groupname = var.ldap_admin_group
  policies  = [vault_policy.admin.name]
  backend   = vault_auth_backend.ldap.path
}

resource "vault_ldap_auth_backend_group" "developers" {
  groupname = var.ldap_developer_group
  policies  = [vault_policy.developer.name]
  backend   = vault_auth_backend.ldap.path
}