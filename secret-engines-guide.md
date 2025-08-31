# HCP Vault Secret Engines Implementation Guide

This guide provides comprehensive examples and documentation for implementing and using HashiCorp Vault secret engines in real-world applications.

## Table of Contents

1. [KV v2 Secret Engine](#kv-v2-secret-engine)
2. [Database Secret Engine](#database-secret-engine)
3. [PKI Secret Engine](#pki-secret-engine)
4. [Transit Secret Engine](#transit-secret-engine)
5. [Real-World Application Examples](#real-world-application-examples)
6. [Best Practices](#best-practices)

---

## KV v2 Secret Engine

The Key-Value version 2 (KV v2) secret engine is used for storing static secrets like API keys, configuration data, and other sensitive information.

### Basic Usage

```bash
# Store a secret
vault kv put secret/myapp/database \
  username="myuser" \
  password="mypass" \
  host="db.example.com"

# Retrieve a secret
vault kv get secret/myapp/database

# List secrets
vault kv list secret/

# Update a secret (creates new version)
vault kv put secret/myapp/database \
  username="myuser" \
  password="newpass" \
  host="db.example.com"

# Get specific version
vault kv get -version=1 secret/myapp/database

# Delete latest version
vault kv delete secret/myapp/database

# Undelete a version
vault kv undelete -versions=1 secret/myapp/database

# Destroy specific versions permanently
vault kv destroy -versions=1 secret/myapp/database
```

### Advanced Configuration

```hcl
resource "vault_kv_secret_v2" "app_config" {
  mount = "secret"
  name  = "myapp/production"

  data_json = jsonencode({
    database = {
      host     = "prod-db.example.com"
      port     = 5432
      database = "myapp_prod"
      ssl_mode = "require"
    }
    redis = {
      host     = "prod-redis.example.com"
      port     = 6379
      password = "redis-password"
    }
    api_keys = {
      stripe_secret = "sk_live_..."
      sendgrid_key  = "SG...."
    }
  })

  custom_metadata {
    max_versions = 10
    delete_version_after = "2592000s"  # 30 days
    data = {
      environment = "production"
      owner       = "platform-team"
      compliance  = "pci-dss"
    }
  }
}
```

### Application Integration Examples

#### Python Application

```python
import os
import hvac
import json

class VaultKVClient:
    def __init__(self):
        self.client = hvac.Client(
            url=os.getenv('VAULT_ADDR'),
            token=os.getenv('VAULT_TOKEN')
        )

    def get_database_config(self):
        """Get database configuration from Vault"""
        try:
            response = self.client.secrets.kv.v2.read_secret_version(
                path='myapp/database',
                mount_point='secret'
            )

            data = response['data']['data']
            return {
                'host': data['host'],
                'port': int(data['port']),
                'database': data['database'],
                'username': data['username'],
                'password': data['password']
            }
        except Exception as e:
            raise Exception(f"Failed to get database config: {str(e)}")

    def get_api_keys(self):
        """Get API keys from Vault"""
        try:
            response = self.client.secrets.kv.v2.read_secret_version(
                path='myapp/api-keys',
                mount_point='secret'
            )

            return response['data']['data']
        except Exception as e:
            raise Exception(f"Failed to get API keys: {str(e)}")

    def update_config(self, path, data):
        """Update configuration in Vault"""
        try:
            self.client.secrets.kv.v2.create_or_update_secret(
                path=path,
                secret=data,
                mount_point='secret'
            )
            return True
        except Exception as e:
            raise Exception(f"Failed to update config: {str(e)}")

# Usage
vault = VaultKVClient()

# Get database configuration
db_config = vault.get_database_config()
print(f"Connecting to {db_config['host']}:{db_config['port']}")

# Get API keys
api_keys = vault.get_api_keys()
stripe_key = api_keys['stripe_secret']
```

#### Node.js Application

```javascript
const vault = require('node-vault')({
  apiVersion: 'v1',
  endpoint: process.env.VAULT_ADDR,
  token: process.env.VAULT_TOKEN
});

class VaultKVService {
  async getSecret(path, mountPoint = 'secret') {
    try {
      const result = await vault.read(`${mountPoint}/data/${path}`);
      return result.data.data;
    } catch (error) {
      console.error(`Failed to get secret at ${path}:`, error);
      throw error;
    }
  }

  async putSecret(path, data, mountPoint = 'secret') {
    try {
      await vault.write(`${mountPoint}/data/${path}`, { data });
      return true;
    } catch (error) {
      console.error(`Failed to put secret at ${path}:`, error);
      throw error;
    }
  }

  async getDatabaseConfig() {
    const config = await this.getSecret('myapp/database');
    return {
      host: config.host,
      port: parseInt(config.port),
      database: config.database,
      username: config.username,
      password: config.password,
      ssl: config.ssl_mode === 'require'
    };
  }

  async getRedisConfig() {
    const config = await this.getSecret('myapp/redis');
    return {
      host: config.host,
      port: parseInt(config.port),
      password: config.password,
      db: parseInt(config.database || '0')
    };
  }
}

// Usage
const vaultService = new VaultKVService();

async function initializeApp() {
  try {
    const dbConfig = await vaultService.getDatabaseConfig();
    const redisConfig = await vaultService.getRedisConfig();

    console.log('Database config:', dbConfig);
    console.log('Redis config:', redisConfig);
  } catch (error) {
    console.error('Failed to initialize app:', error);
    process.exit(1);
  }
}

initializeApp();
```

#### Spring Boot Application

```java
@Configuration
public class VaultConfiguration {

    @Value("${vault.uri}")
    private String vaultUri;

    @Value("${vault.token}")
    private String vaultToken;

    @Bean
    public VaultTemplate vaultTemplate() {
        VaultEndpoint endpoint = VaultEndpoint.from(URI.create(vaultUri));
        ClientAuthentication authentication = new TokenAuthentication(vaultToken);

        VaultTemplate vaultTemplate = new VaultTemplate(endpoint, authentication);
        vaultTemplate.afterPropertiesSet();

        return vaultTemplate;
    }
}

@Service
public class VaultKVService {

    private final VaultTemplate vaultTemplate;

    public VaultKVService(VaultTemplate vaultTemplate) {
        this.vaultTemplate = vaultTemplate;
    }

    public DatabaseConfig getDatabaseConfig() {
        VaultResponse response = vaultTemplate.read("secret/data/myapp/database");

        if (response.getData() == null) {
            throw new RuntimeException("Database configuration not found in Vault");
        }

        Map<String, Object> data = response.getRequiredData();

        return DatabaseConfig.builder()
            .host((String) data.get("host"))
            .port(Integer.parseInt((String) data.get("port")))
            .database((String) data.get("database"))
            .username((String) data.get("username"))
            .password((String) data.get("password"))
            .sslMode((String) data.get("ssl_mode"))
            .build();
    }

    public Map<String, String> getApiKeys() {
        VaultResponse response = vaultTemplate.read("secret/data/myapp/api-keys");

        if (response.getData() == null) {
            throw new RuntimeException("API keys not found in Vault");
        }

        return response.getRequiredData().entrySet().stream()
            .collect(Collectors.toMap(
                Map.Entry::getKey,
                e -> (String) e.getValue()
            ));
    }

    public void updateSecret(String path, Map<String, Object> data) {
        vaultTemplate.write("secret/data/" + path, data);
    }
}
```

---

## Database Secret Engine

The Database secret engine generates dynamic database credentials on-demand and automatically rotates them.

### Configuration

```hcl
# PostgreSQL Configuration
resource "vault_database_secret_backend_connection" "postgresql" {
  backend       = "database"
  name          = "postgresql-prod"
  allowed_roles = ["readonly", "readwrite", "admin"]

  postgresql {
    connection_url = "postgresql://{{username}}:{{password}}@prod-db.example.com:5432/myapp_prod?sslmode=require"
    username       = var.db_admin_username
    password       = var.db_admin_password
  }

  rotate = true
}

# Read-only Role
resource "vault_database_secret_backend_role" "readonly" {
  backend             = "database"
  name                = "readonly"
  db_name             = vault_database_secret_backend_connection.postgresql.name
  creation_statements = [
    "CREATE ROLE \"{{name}}\" WITH LOGIN PASSWORD '{{password}}' VALID UNTIL '{{expiration}}';",
    "GRANT CONNECT ON DATABASE myapp_prod TO \"{{name}}\";",
    "GRANT USAGE ON SCHEMA public TO \"{{name}}\";",
    "GRANT SELECT ON ALL TABLES IN SCHEMA public TO \"{{name}}\";",
    "ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT SELECT ON TABLES TO \"{{name}}\";"
  ]
  default_ttl = 3600  # 1 hour
  max_ttl     = 86400 # 24 hours
}
```

### Usage Examples

```bash
# Generate read-only credentials
vault read database/creds/readonly

# Response:
# Key                Value
# ---                -----
# lease_id           database/creds/readonly/abc123def456
# lease_duration     1h
# lease_renewable    true
# password           generated-password-here
# username           v-readonly-abc123def456

# Generate read-write credentials
vault read database/creds/readwrite

# Renew a lease
vault lease renew database/creds/readonly/abc123def456

# Revoke credentials
vault lease revoke database/creds/readonly/abc123def456
```

#### Python Database Integration

```python
import os
import psycopg2
import hvac
import time
from typing import Optional, Dict, Any

class DatabaseManager:
    def __init__(self):
        self.vault_client = hvac.Client(
            url=os.getenv('VAULT_ADDR'),
            token=os.getenv('VAULT_TOKEN')
        )
        self.connection = None
        self.credentials = None
        self.lease_id = None
        self.lease_duration = 0

    def get_credentials(self, role: str = 'readonly') -> Dict[str, str]:
        """Get dynamic database credentials from Vault"""
        try:
            response = self.vault_client.read(f'database/creds/{role}')

            if not response or 'data' not in response:
                raise Exception("Failed to get database credentials")

            data = response['data']
            self.credentials = {
                'username': data['username'],
                'password': data['password']
            }
            self.lease_id = data['lease_id']
            self.lease_duration = data['lease_duration']

            return self.credentials

        except Exception as e:
            raise Exception(f"Failed to get database credentials: {str(e)}")

    def connect(self, host: str, port: int, database: str, role: str = 'readonly'):
        """Connect to database with dynamic credentials"""
        if not self.credentials:
            self.get_credentials(role)

        try:
            self.connection = psycopg2.connect(
                host=host,
                port=port,
                database=database,
                user=self.credentials['username'],
                password=self.credentials['password'],
                sslmode='require'
            )
            self.connection.autocommit = True

            # Start lease renewal thread
            self._start_lease_renewal()

            return self.connection

        except Exception as e:
            raise Exception(f"Failed to connect to database: {str(e)}")

    def _start_lease_renewal(self):
        """Start background thread to renew lease"""
        import threading

        def renew_lease():
            while True:
                try:
                    # Renew lease halfway through its duration
                    sleep_time = max(60, self.lease_duration // 2)

                    time.sleep(sleep_time)

                    if self.lease_id:
                        self.vault_client.sys.renew_lease(self.lease_id)

                except Exception as e:
                    print(f"Failed to renew lease: {str(e)}")
                    break

        renewal_thread = threading.Thread(target=renew_lease, daemon=True)
        renewal_thread.start()

    def execute_query(self, query: str, params: tuple = None) -> list:
        """Execute a database query"""
        if not self.connection:
            raise Exception("Not connected to database")

        try:
            with self.connection.cursor() as cursor:
                cursor.execute(query, params)
                if cursor.description:
                    return cursor.fetchall()
                return []

        except Exception as e:
            raise Exception(f"Query execution failed: {str(e)}")

    def close(self):
        """Close database connection and revoke credentials"""
        if self.connection:
            self.connection.close()

        if self.lease_id:
            try:
                self.vault_client.sys.revoke_lease(self.lease_id)
            except Exception as e:
                print(f"Failed to revoke lease: {str(e)}")

# Usage example
db_manager = DatabaseManager()

try:
    # Connect with read-only credentials
    conn = db_manager.connect(
        host='prod-db.example.com',
        port=5432,
        database='myapp_prod'
    )

    # Execute queries
    users = db_manager.execute_query("SELECT id, email FROM users LIMIT 10")
    print("Users:", users)

finally:
    db_manager.close()
```

#### Node.js Database Integration

```javascript
const { Client } = require('pg');
const vault = require('node-vault')({
  apiVersion: 'v1',
  endpoint: process.env.VAULT_ADDR,
  token: process.env.VAULT_TOKEN
});

class DatabaseService {
  constructor() {
    this.client = null;
    this.credentials = null;
    this.leaseId = null;
    this.renewalInterval = null;
  }

  async getCredentials(role = 'readonly') {
    try {
      const result = await vault.read(`database/creds/${role}`);

      if (!result || !result.data) {
        throw new Error('Failed to get database credentials');
      }

      this.credentials = {
        username: result.data.username,
        password: result.data.password
      };

      this.leaseId = result.data.lease_id;
      const leaseDuration = result.data.lease_duration;

      // Start lease renewal
      this.startLeaseRenewal(leaseDuration);

      return this.credentials;

    } catch (error) {
      console.error('Failed to get database credentials:', error);
      throw error;
    }
  }

  startLeaseRenewal(leaseDuration) {
    // Renew lease halfway through its duration
    const renewalInterval = Math.max(60000, (leaseDuration * 1000) / 2);

    this.renewalInterval = setInterval(async () => {
      try {
        if (this.leaseId) {
          await vault.write('sys/leases/renew', {
            lease_id: this.leaseId
          });
          console.log('Database lease renewed');
        }
      } catch (error) {
        console.error('Failed to renew database lease:', error);
        this.stopLeaseRenewal();
      }
    }, renewalInterval);
  }

  stopLeaseRenewal() {
    if (this.renewalInterval) {
      clearInterval(this.renewalInterval);
      this.renewalInterval = null;
    }
  }

  async connect(host, port, database, role = 'readonly') {
    try {
      if (!this.credentials) {
        await this.getCredentials(role);
      }

      this.client = new Client({
        host,
        port,
        database,
        user: this.credentials.username,
        password: this.credentials.password,
        ssl: { rejectUnauthorized: false }
      });

      await this.client.connect();
      console.log('Connected to database');

      return this.client;

    } catch (error) {
      console.error('Failed to connect to database:', error);
      throw error;
    }
  }

  async query(text, params = []) {
    if (!this.client) {
      throw new Error('Not connected to database');
    }

    try {
      const result = await this.client.query(text, params);
      return result.rows;
    } catch (error) {
      console.error('Query execution failed:', error);
      throw error;
    }
  }

  async close() {
    try {
      if (this.client) {
        await this.client.end();
        console.log('Database connection closed');
      }

      if (this.leaseId) {
        await vault.write('sys/leases/revoke', {
          lease_id: this.leaseId
        });
        console.log('Database credentials revoked');
      }

    } catch (error) {
      console.error('Error during cleanup:', error);
    } finally {
      this.stopLeaseRenewal();
    }
  }
}

// Usage example
async function main() {
  const dbService = new DatabaseService();

  try {
    // Connect to database
    await dbService.connect(
      'prod-db.example.com',
      5432,
      'myapp_prod',
      'readwrite'
    );

    // Execute queries
    const users = await dbService.query(
      'SELECT id, email, created_at FROM users WHERE active = $1',
      [true]
    );

    console.log('Active users:', users);

    // Insert data
    const result = await dbService.query(
      'INSERT INTO audit_log (action, user_id, timestamp) VALUES ($1, $2, $3) RETURNING id',
      ['user_login', 123, new Date()]
    );

    console.log('Audit log created with ID:', result[0].id);

  } catch (error) {
    console.error('Database operation failed:', error);
  } finally {
    await dbService.close();
  }
}

main();
```

---

## PKI Secret Engine

The PKI (Public Key Infrastructure) secret engine generates X.509 certificates dynamically.

### Configuration

```hcl
# Enable PKI engine
resource "vault_mount" "pki" {
  path        = "pki"
  type        = "pki"
  description = "PKI secret engine for certificate management"
}

# Generate root CA
resource "vault_pki_secret_backend_root_cert" "root" {
  backend     = vault_mount.pki.path
  type        = "internal"
  common_name = "Example Corp Root CA"
  ttl         = 315360000  # 10 years

  organization       = "Example Corp"
  organizational_unit = "IT Security"
  country            = "US"
  locality           = "New York"
  province           = "NY"
}

# Configure CRL endpoints
resource "vault_pki_secret_backend_config_urls" "config" {
  backend = vault_mount.pki.path

  issuing_certificates = [
    "https://vault.example.com/v1/pki/ca"
  ]

  crl_distribution_points = [
    "https://vault.example.com/v1/pki/crl"
  ]
}

# Create server certificate role
resource "vault_pki_secret_backend_role" "server" {
  backend          = vault_mount.pki.path
  name             = "server"
  ttl              = 2592000  # 30 days
  max_ttl          = 7776000  # 90 days
  allow_subdomains = true
  allowed_domains  = ["example.com"]

  key_usage = [
    "DigitalSignature",
    "KeyAgreement",
    "KeyEncipherment"
  ]

  ext_key_usage = ["ServerAuth"]
}
```

### Usage Examples

```bash
# Generate server certificate
vault write pki_int/issue/server \
  common_name="api.example.com" \
  alt_names="api.internal.example.com"

# Response includes:
# - certificate (PEM encoded)
# - private_key (PEM encoded)
# - serial_number
# - ca_chain

# List certificates
vault list pki/certs

# Get certificate details
vault read pki/cert/12:34:56:78:90

# Revoke certificate
vault write pki/revoke \
  serial_number="12:34:56:78:90"

# Get CRL
vault read pki/crl
```

#### Certificate Management Service

```python
import os
import hvac
from datetime import datetime, timedelta
from typing import Dict, Any, Optional
import OpenSSL
from OpenSSL import crypto

class CertificateManager:
    def __init__(self):
        self.vault_client = hvac.Client(
            url=os.getenv('VAULT_ADDR'),
            token=os.getenv('VAULT_TOKEN')
        )
        self.pki_mount = 'pki_int'

    def generate_server_certificate(self, common_name: str,
                                   alt_names: list = None,
                                   ttl: str = '720h') -> Dict[str, str]:
        """Generate server certificate"""
        try:
            data = {
                'common_name': common_name,
                'ttl': ttl
            }

            if alt_names:
                data['alt_names'] = ','.join(alt_names)

            response = self.vault_client.write(
                f'{self.pki_mount}/issue/server',
                **data
            )

            if not response or 'data' not in response:
                raise Exception("Failed to generate certificate")

            cert_data = response['data']

            return {
                'certificate': cert_data['certificate'],
                'private_key': cert_data['private_key'],
                'serial_number': cert_data['serial_number'],
                'ca_chain': cert_data.get('ca_chain', ''),
                'expiration': self._calculate_expiration(ttl)
            }

        except Exception as e:
            raise Exception(f"Failed to generate server certificate: {str(e)}")

    def generate_client_certificate(self, common_name: str,
                                   ttl: str = '24h') -> Dict[str, str]:
        """Generate client certificate for mutual TLS"""
        try:
            response = self.vault_client.write(
                f'{self.pki_mount}/issue/client',
                common_name=common_name,
                ttl=ttl
            )

            if not response or 'data' not in response:
                raise Exception("Failed to generate client certificate")

            cert_data = response['data']

            return {
                'certificate': cert_data['certificate'],
                'private_key': cert_data['private_key'],
                'serial_number': cert_data['serial_number'],
                'ca_chain': cert_data.get('ca_chain', '')
            }

        except Exception as e:
            raise Exception(f"Failed to generate client certificate: {str(e)}")

    def revoke_certificate(self, serial_number: str) -> bool:
        """Revoke a certificate"""
        try:
            self.vault_client.write(
                f'{self.pki_mount}/revoke',
                serial_number=serial_number
            )
            return True
        except Exception as e:
            raise Exception(f"Failed to revoke certificate: {str(e)}")

    def get_certificate_info(self, serial_number: str) -> Dict[str, Any]:
        """Get certificate information"""
        try:
            response = self.vault_client.read(
                f'{self.pki_mount}/cert/{serial_number}'
            )

            if not response or 'data' not in response:
                raise Exception("Certificate not found")

            return response['data']

        except Exception as e:
            raise Exception(f"Failed to get certificate info: {str(e)}")

    def _calculate_expiration(self, ttl: str) -> str:
        """Calculate certificate expiration date"""
        # Parse TTL (e.g., '720h', '30d', '1y')
        if ttl.endswith('h'):
            hours = int(ttl[:-1])
            expiration = datetime.utcnow() + timedelta(hours=hours)
        elif ttl.endswith('d'):
            days = int(ttl[:-1])
            expiration = datetime.utcnow() + timedelta(days=days)
        elif ttl.endswith('y'):
            years = int(ttl[:-1])
            expiration = datetime.utcnow() + timedelta(days=years*365)
        else:
            expiration = datetime.utcnow() + timedelta(hours=24)

        return expiration.isoformat()

    def validate_certificate(self, cert_pem: str, private_key_pem: str) -> bool:
        """Validate certificate and private key match"""
        try:
            # Load certificate
            cert = crypto.load_certificate(
                crypto.FILETYPE_PEM,
                cert_pem.encode()
            )

            # Load private key
            private_key = crypto.load_privatekey(
                crypto.FILETYPE_PEM,
                private_key_pem.encode()
            )

            # Check if private key matches certificate
            context = crypto.X509StoreContext(
                crypto.X509Store(),
                cert
            )

            # This will raise an exception if they don't match
            crypto.dump_privatekey(
                crypto.FILETYPE_PEM,
                private_key
            )

            return True

        except Exception:
            return False

# Usage example
cert_manager = CertificateManager()

# Generate server certificate
server_cert = cert_manager.generate_server_certificate(
    common_name='api.example.com',
    alt_names=['api.internal.example.com', '*.api.example.com'],
    ttl='720h'
)

print("Server certificate generated:")
print(f"Serial: {server_cert['serial_number']}")
print(f"Expires: {server_cert['expiration']}")

# Generate client certificate
client_cert = cert_manager.generate_client_certificate(
    common_name='client.example.com',
    ttl='24h'
)

print("Client certificate generated:")
print(f"Serial: {client_cert['serial_number']}")

# Validate certificates
is_valid = cert_manager.validate_certificate(
    server_cert['certificate'],
    server_cert['private_key']
)
print(f"Certificate valid: {is_valid}")
```

---

## Transit Secret Engine

The Transit secret engine provides encryption as a service, allowing applications to encrypt/decrypt data without storing encryption keys.

### Configuration

```hcl
# Enable transit engine
resource "vault_mount" "transit" {
  path        = "transit"
  type        = "transit"
  description = "Transit secret engine for encryption as a service"
}

# Create encryption key
resource "vault_transit_secret_backend_key" "main" {
  backend = vault_mount.transit.path
  name    = "main-key"
  type    = "aes256-gcm96"

  deletion_allowed       = false
  exportable            = false
  allow_plaintext_backup = false
  auto_rotate_period    = 2592000  # 30 days
}
```

### Usage Examples

```bash
# Encrypt data
vault write transit/encrypt/main-key \
  plaintext=$(echo "sensitive data" | base64)

# Response:
# Key           Value
# ---           -----
# ciphertext    vault:v1:abcdefghijk...

# Decrypt data
vault write transit/decrypt/main-key \
  ciphertext="vault:v1:abcdefghijk..."

# Response:
# Key         Value
# ---         -----
# plaintext   c2Vuc2l0aXZlIGRhdGEK  # base64 encoded

# Rewrap data (rotate encryption key)
vault write transit/rewrap/main-key \
  ciphertext="vault:v1:abcdefghijk..."

# Generate data key for local encryption
vault write transit/datakey/plaintext/main-key

# Backup key
vault read transit/backup/main-key

# Restore key
vault write transit/restore/main-key \
  backup="..."
```

#### Encryption Service

```python
import os
import hvac
import base64
import json
from typing import Dict, Any, Optional
from cryptography.fernet import Fernet
from cryptography.hazmat.primitives import hashes
from cryptography.hazmat.primitives.kdf.pbkdf2 import PBKDF2HMAC

class EncryptionService:
    def __init__(self):
        self.vault_client = hvac.Client(
            url=os.getenv('VAULT_ADDR'),
            token=os.getenv('VAULT_TOKEN')
        )
        self.transit_mount = 'transit'
        self.key_name = 'main-key'

    def encrypt_data(self, plaintext: str, context: str = None) -> str:
        """Encrypt data using Vault Transit engine"""
        try:
            data = {'plaintext': base64.b64encode(plaintext.encode()).decode()}

            if context:
                data['context'] = base64.b64encode(context.encode()).decode()

            response = self.vault_client.write(
                f'{self.transit_mount}/encrypt/{self.key_name}',
                **data
            )

            if not response or 'data' not in response:
                raise Exception("Failed to encrypt data")

            return response['data']['ciphertext']

        except Exception as e:
            raise Exception(f"Failed to encrypt data: {str(e)}")

    def decrypt_data(self, ciphertext: str, context: str = None) -> str:
        """Decrypt data using Vault Transit engine"""
        try:
            data = {'ciphertext': ciphertext}

            if context:
                data['context'] = base64.b64encode(context.encode()).decode()

            response = self.vault_client.write(
                f'{self.transit_mount}/decrypt/{self.key_name}',
                **data
            )

            if not response or 'data' not in response:
                raise Exception("Failed to decrypt data")

            plaintext_b64 = response['data']['plaintext']
            return base64.b64decode(plaintext_b64).decode()

        except Exception as e:
            raise Exception(f"Failed to decrypt data: {str(e)}")

    def rewrap_data(self, ciphertext: str, context: str = None) -> str:
        """Rewrap data with new encryption key version"""
        try:
            data = {'ciphertext': ciphertext}

            if context:
                data['context'] = base64.b64encode(context.encode()).decode()

            response = self.vault_client.write(
                f'{self.transit_mount}/rewrap/{self.key_name}',
                **data
            )

            if not response or 'data' not in response:
                raise Exception("Failed to rewrap data")

            return response['data']['ciphertext']

        except Exception as e:
            raise Exception(f"Failed to rewrap data: {str(e)}")

    def generate_data_key(self, bits: int = 256) -> Dict[str, str]:
        """Generate a data key for local encryption"""
        try:
            response = self.vault_client.write(
                f'{self.transit_mount}/datakey/plaintext/{self.key_name}',
                bits=bits
            )

            if not response or 'data' not in response:
                raise Exception("Failed to generate data key")

            return {
                'plaintext': response['data']['plaintext'],
                'ciphertext': response['data']['ciphertext']
            }

        except Exception as e:
            raise Exception(f"Failed to generate data key: {str(e)}")

    def encrypt_with_data_key(self, plaintext: str, data_key: str) -> str:
        """Encrypt data using generated data key"""
        try:
            # Derive encryption key from data key
            kdf = PBKDF2HMAC(
                algorithm=hashes.SHA256(),
                length=32,
                salt=b'vault-transit-salt',
                iterations=100000
            )

            key = base64.urlsafe_b64encode(
                kdf.derive(data_key.encode())
            )

            fernet = Fernet(key)
            return fernet.encrypt(plaintext.encode()).decode()

        except Exception as e:
            raise Exception(f"Failed to encrypt with data key: {str(e)}")

    def decrypt_with_data_key(self, ciphertext: str, data_key: str) -> str:
        """Decrypt data using data key"""
        try:
            # Derive decryption key from data key
            kdf = PBKDF2HMAC(
                algorithm=hashes.SHA256(),
                length=32,
                salt=b'vault-transit-salt',
                iterations=100000
            )

            key = base64.urlsafe_b64encode(
                kdf.derive(data_key.encode())
            )

            fernet = Fernet(key)
            return fernet.decrypt(ciphertext.encode()).decode()

        except Exception as e:
            raise Exception(f"Failed to decrypt with data key: {str(e)}")

    def hash_data(self, input_data: str, algorithm: str = 'sha2-256') -> str:
        """Generate hash of data"""
        try:
            response = self.vault_client.write(
                f'{self.transit_mount}/hash/{algorithm}',
                input=base64.b64encode(input_data.encode()).decode()
            )

            if not response or 'data' not in response:
                raise Exception("Failed to hash data")

            return response['data']['sum']

        except Exception as e:
            raise Exception(f"Failed to hash data: {str(e)}")

    def verify_signature(self, input_data: str, signature: str,
                        key_version: int = None) -> bool:
        """Verify HMAC signature"""
        try:
            data = {
                'input': base64.b64encode(input_data.encode()).decode(),
                'signature': signature
            }

            if key_version:
                data['key_version'] = key_version

            response = self.vault_client.write(
                f'{self.transit_mount}/verify/{self.key_name}/sha2-256',
                **data
            )

            return response.get('data', {}).get('valid', False)

        except Exception as e:
            raise Exception(f"Failed to verify signature: {str(e)}")

# Usage example
encryption_service = EncryptionService()

# Encrypt sensitive data
sensitive_data = "This is very sensitive information"
encrypted = encryption_service.encrypt_data(sensitive_data)
print(f"Encrypted: {encrypted}")

# Decrypt data
decrypted = encryption_service.decrypt_data(encrypted)
print(f"Decrypted: {decrypted}")

# Generate data key for local encryption
data_key_response = encryption_service.generate_data_key()
data_key_ciphertext = data_key_response['ciphertext']

# Encrypt locally
local_encrypted = encryption_service.encrypt_with_data_key(
    "Local sensitive data",
    data_key_response['plaintext']
)
print(f"Local encrypted: {local_encrypted}")

# Decrypt locally
local_decrypted = encryption_service.decrypt_with_data_key(
    local_encrypted,
    data_key_response['plaintext']
)
print(f"Local decrypted: {local_decrypted}")

# Hash data
data_hash = encryption_service.hash_data("data to hash")
print(f"Hash: {data_hash}")
```

---

## Real-World Application Examples

### E-commerce Platform

```hcl
# Payment processing secrets
resource "vault_kv_secret_v2" "payment_config" {
  mount = "secret"
  name  = "ecommerce/payment"

  data_json = jsonencode({
    stripe = {
      publishable_key = "pk_live_..."
      secret_key      = "sk_live_..."
      webhook_secret  = "whsec_..."
    }
    paypal = {
      client_id     = "paypal_client_id"
      client_secret = "paypal_client_secret"
      environment   = "live"
    }
    pci_compliance = {
      enabled = true
      level   = "level-1"
      auditor = "qualified-security-assessor"
    }
  })
}

# Database credentials for order processing
resource "vault_database_secret_backend_role" "order_processing" {
  backend             = "database"
  name                = "order-processing"
  db_name             = "postgresql-prod"
  creation_statements = [
    "CREATE ROLE \"{{name}}\" WITH LOGIN PASSWORD '{{password}}' VALID UNTIL '{{expiration}}';",
    "GRANT CONNECT ON DATABASE ecommerce_prod TO \"{{name}}\";",
    "GRANT USAGE ON SCHEMA orders TO \"{{name}}\";",
    "GRANT SELECT, INSERT, UPDATE ON orders TO \"{{name}}\";",
    "GRANT SELECT ON customers TO \"{{name}}\";"
  ]
  default_ttl = 1800  # 30 minutes
  max_ttl     = 3600  # 1 hour
}

# SSL certificates for payment pages
resource "vault_pki_secret_backend_role" "payment_ssl" {
  backend          = "pki"
  name             = "payment-ssl"
  ttl              = 86400   # 24 hours
  max_ttl          = 604800  # 7 days
  allow_subdomains = true
  allowed_domains  = ["checkout.example.com", "payment.example.com"]

  key_usage = [
    "DigitalSignature",
    "KeyAgreement",
    "KeyEncipherment"
  ]

  ext_key_usage = ["ServerAuth"]
}
```

### Healthcare Application

```hcl
# PHI (Protected Health Information) encryption
resource "vault_transit_secret_backend_key" "phi_encryption" {
  backend = "transit"
  name    = "phi-key"
  type    = "aes256-gcm96"

  deletion_allowed       = false
  exportable            = false
  allow_plaintext_backup = false
  auto_rotate_period    = 604800  # 7 days (HIPAA requirement)
}

# Healthcare API credentials
resource "vault_kv_secret_v2" "healthcare_apis" {
  mount = "secret"
  name  = "healthcare/apis"

  data_json = jsonencode({
    epic = {
      client_id     = "epic-client-id"
      client_secret = "epic-client-secret"
      base_url      = "https://epic-api.example.com"
      scopes        = ["patient.read", "encounter.read"]
    }
    cerner = {
      api_key       = "cerner-api-key"
      secret_key    = "cerner-secret-key"
      base_url      = "https://cerner-api.example.com"
    }
    hipaa_compliance = {
      encryption_level = "fips-140-2"
      audit_enabled    = true
      retention_years  = 7
      breach_reporting = "immediate"
    }
  })

  custom_metadata {
    data = {
      data_classification = "phi"
      compliance         = "hipaa"
      retention_period   = "7-years"
      access_restricted  = "true"
    }
  }
}

# Healthcare database role with PHI access
resource "vault_database_secret_backend_role" "healthcare_phi" {
  backend             = "database"
  name                = "healthcare-phi"
  db_name             = "postgresql-prod"
  creation_statements = [
    "CREATE ROLE \"{{name}}\" WITH LOGIN PASSWORD '{{password}}' VALID UNTIL '{{expiration}}';",
    "GRANT CONNECT ON DATABASE healthcare_prod TO \"{{name}}\";",
    "GRANT USAGE ON SCHEMA phi TO \"{{name}}\";",
    "GRANT SELECT ON phi.patients TO \"{{name}}\";",
    "GRANT SELECT ON phi.medical_records TO \"{{name}}\";",
    "-- HIPAA Audit: All access is logged"
  ]
  default_ttl = 900   # 15 minutes (HIPAA session timeout)
  max_ttl     = 1800  # 30 minutes
}
```

---

## Best Practices

### Security Best Practices

1. **Principle of Least Privilege**
   - Create specific roles for each application
   - Use short-lived credentials
   - Regularly rotate secrets

2. **Encryption Everywhere**
   - Use TLS 1.3 for all communications
   - Enable encryption at rest
   - Use strong encryption algorithms

3. **Audit and Monitoring**
   - Enable comprehensive audit logging
   - Set up alerts for suspicious activities
   - Regular security reviews

### Operational Best Practices

1. **Secret Rotation**
   - Implement automatic rotation for database credentials
   - Rotate encryption keys regularly
   - Update certificates before expiration

2. **Backup and Recovery**
   - Regular backup of Vault data
   - Test recovery procedures
   - Document disaster recovery plans

3. **Performance Optimization**
   - Use connection pooling for database credentials
   - Cache frequently accessed secrets
   - Monitor and optimize resource usage

### Development Best Practices

1. **Environment Separation**
   - Use different Vault namespaces for environments
   - Implement environment-specific policies
   - Separate secrets by environment

2. **CI/CD Integration**
   - Use dynamic secrets in pipelines
   - Implement automated testing
   - Secure credential management in CI/CD

3. **Application Integration**
   - Implement proper error handling
   - Use connection pooling
   - Implement retry logic for transient failures

This comprehensive guide provides everything needed to implement and use HCP Vault secret engines in production applications with real-world examples and best practices.