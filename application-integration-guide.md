# HCP Vault Application Integration Guide

This guide provides comprehensive examples of integrating HCP Vault with popular programming languages, frameworks, and application architectures.

## Table of Contents

1. [Spring Boot Integration](#spring-boot-integration)
2. [Node.js Integration](#nodejs-integration)
3. [Python Integration](#python-integration)
4. [Go Integration](#go-integration)
5. [React/JavaScript SPA Integration](#reactjavascript-spa-integration)
6. [Docker Integration](#docker-integration)
7. [Kubernetes Integration](#kubernetes-integration)
8. [CI/CD Pipeline Integration](#cicd-pipeline-integration)
9. [Microservices Architecture](#microservices-architecture)
10. [Legacy Application Integration](#legacy-application-integration)

---

## Spring Boot Integration

### Spring Cloud Vault Configuration

#### 1. Dependencies

```xml
<dependency>
    <groupId>org.springframework.cloud</groupId>
    <artifactId>spring-cloud-starter-vault-config</artifactId>
    <version>4.0.0</version>
</dependency>

<dependency>
    <groupId>org.springframework.cloud</groupId>
    <artifactId>spring-cloud-vault-config-databases</artifactId>
    <version>4.0.0</version>
</dependency>

<dependency>
    <groupId>org.springframework.cloud</groupId>
    <artifactId>spring-cloud-vault-config-consul</artifactId>
    <version>4.0.0</version>
</dependency>
```

#### 2. Application Properties

```yaml
# bootstrap.yml or bootstrap.properties
spring:
  application:
    name: my-spring-app
  cloud:
    vault:
      enabled: true
      host: vault.example.com
      port: 8200
      scheme: https
      authentication: TOKEN
      token: ${VAULT_TOKEN}
      kv:
        enabled: true
        backend: secret
        application-name: ${spring.application.name}
        profiles: ${spring.profiles.active}
        default-context: application
      database:
        enabled: true
        role: readwrite
        backend: database
      pki:
        enabled: true
        role: server
        backend: pki
      generic:
        enabled: true
```

#### 3. Vault Configuration Class

```java
@Configuration
@EnableVaultRepositories
public class VaultConfiguration {

    @Bean
    public VaultTemplate vaultTemplate(VaultEndpoint vaultEndpoint,
                                     ClientAuthentication clientAuthentication) {
        return new VaultTemplate(vaultEndpoint, clientAuthentication);
    }

    @Bean
    public VaultEndpoint vaultEndpoint() {
        return VaultEndpoint.create("vault.example.com", 8200);
    }

    @Bean
    public ClientAuthentication clientAuthentication() {
        return new TokenAuthentication(System.getenv("VAULT_TOKEN"));
    }
}
```

#### 4. Database Configuration with Dynamic Credentials

```java
@Configuration
public class DatabaseConfiguration {

    @Autowired
    private VaultTemplate vaultTemplate;

    @Bean
    @ConfigurationProperties(prefix = "spring.datasource")
    public DataSource dataSource() {
        // Get dynamic database credentials
        VaultResponse response = vaultTemplate.read("database/creds/readwrite");

        if (response.getData() == null) {
            throw new RuntimeException("Failed to get database credentials from Vault");
        }

        Map<String, Object> credentials = response.getRequiredData();

        return DataSourceBuilder.create()
            .url("jdbc:postgresql://" + System.getenv("DB_HOST") + ":5432/myapp")
            .username((String) credentials.get("username"))
            .password((String) credentials.get("password"))
            .build();
    }
}
```

#### 5. Service Layer with Vault Integration

```java
@Service
public class UserService {

    private final VaultTemplate vaultTemplate;
    private final JdbcTemplate jdbcTemplate;

    @Autowired
    public UserService(VaultTemplate vaultTemplate, JdbcTemplate jdbcTemplate) {
        this.vaultTemplate = vaultTemplate;
        this.jdbcTemplate = jdbcTemplate;
    }

    public User createUser(CreateUserRequest request) {
        // Encrypt sensitive data before storing
        String encryptedEmail = encryptData(request.getEmail());
        String encryptedSSN = encryptData(request.getSsn());

        // Store user with encrypted data
        jdbcTemplate.update(
            "INSERT INTO users (username, encrypted_email, encrypted_ssn, created_at) VALUES (?, ?, ?, ?)",
            request.getUsername(), encryptedEmail, encryptedSSN, LocalDateTime.now()
        );

        return getUserByUsername(request.getUsername());
    }

    public User getUserByUsername(String username) {
        return jdbcTemplate.queryForObject(
            "SELECT * FROM users WHERE username = ?",
            new BeanPropertyRowMapper<>(User.class),
            username
        );
    }

    private String encryptData(String plaintext) {
        try {
            VaultResponse response = vaultTemplate.write("transit/encrypt/main-key",
                Collections.singletonMap("plaintext",
                    Base64.getEncoder().encodeToString(plaintext.getBytes())));

            return response.getRequiredData().get("ciphertext");
        } catch (Exception e) {
            throw new RuntimeException("Failed to encrypt data", e);
        }
    }

    private String decryptData(String ciphertext) {
        try {
            VaultResponse response = vaultTemplate.write("transit/decrypt/main-key",
                Collections.singletonMap("ciphertext", ciphertext));

            String plaintext = response.getRequiredData().get("plaintext");
            return new String(Base64.getDecoder().decode(plaintext));
        } catch (Exception e) {
            throw new RuntimeException("Failed to decrypt data", e);
        }
    }
}
```

#### 6. Certificate Management

```java
@Service
public class CertificateService {

    private final VaultTemplate vaultTemplate;

    @Autowired
    public CertificateService(VaultTemplate vaultTemplate) {
        this.vaultTemplate = vaultTemplate;
    }

    public CertificateBundle generateServerCertificate(String commonName) {
        try {
            Map<String, Object> request = new HashMap<>();
            request.put("common_name", commonName);
            request.put("ttl", "720h");

            VaultResponse response = vaultTemplate.write("pki_int/issue/server", request);

            Map<String, Object> data = response.getRequiredData();

            return CertificateBundle.builder()
                .certificate((String) data.get("certificate"))
                .privateKey((String) data.get("private_key"))
                .serialNumber((String) data.get("serial_number"))
                .caChain((String) data.get("ca_chain"))
                .build();

        } catch (Exception e) {
            throw new RuntimeException("Failed to generate certificate", e);
        }
    }

    public void revokeCertificate(String serialNumber) {
        try {
            vaultTemplate.write("pki_int/revoke",
                Collections.singletonMap("serial_number", serialNumber));
        } catch (Exception e) {
            throw new RuntimeException("Failed to revoke certificate", e);
        }
    }
}
```

#### 7. Configuration Properties from Vault

```java
@ConfigurationProperties(prefix = "app")
public class AppProperties {

    private Database database = new Database();
    private Api api = new Api();
    private Security security = new Security();

    // Getters and setters...

    public static class Database {
        private String host;
        private int port = 5432;
        private String name;
        // Getters and setters...
    }

    public static class Api {
        private String baseUrl;
        private String key;
        private int timeout = 30;
        // Getters and setters...
    }

    public static class Security {
        private String jwtSecret;
        private int tokenExpiration = 3600;
        // Getters and setters...
    }
}
```

---

## Node.js Integration

### Express.js Application with Vault

#### 1. Dependencies

```json
{
  "dependencies": {
    "express": "^4.18.0",
    "node-vault": "^0.10.0",
    "pg": "^8.8.0",
    "redis": "^4.3.0",
    "jsonwebtoken": "^9.0.0",
    "helmet": "^6.0.0",
    "compression": "^1.7.4"
  }
}
```

#### 2. Vault Client Configuration

```javascript
const vault = require('node-vault')({
  apiVersion: 'v1',
  endpoint: process.env.VAULT_ADDR || 'https://vault.example.com',
  token: process.env.VAULT_TOKEN
});

class VaultService {
  constructor() {
    this.vault = vault;
    this.cache = new Map();
    this.cacheTimeout = 5 * 60 * 1000; // 5 minutes
  }

  async getSecret(path, useCache = true) {
    const cacheKey = `secret:${path}`;

    if (useCache && this.cache.has(cacheKey)) {
      const cached = this.cache.get(cacheKey);
      if (Date.now() - cached.timestamp < this.cacheTimeout) {
        return cached.data;
      }
    }

    try {
      const result = await this.vault.read(`secret/data/${path}`);

      if (result && result.data) {
        const data = result.data.data;

        if (useCache) {
          this.cache.set(cacheKey, {
            data,
            timestamp: Date.now()
          });
        }

        return data;
      }

      throw new Error(`Secret not found: ${path}`);

    } catch (error) {
      console.error(`Failed to get secret ${path}:`, error);
      throw error;
    }
  }

  async getDatabaseCredentials(role = 'readwrite') {
    try {
      const result = await this.vault.read(`database/creds/${role}`);

      if (!result || !result.data) {
        throw new Error('Failed to get database credentials');
      }

      const credentials = {
        username: result.data.username,
        password: result.data.password,
        host: process.env.DB_HOST,
        port: parseInt(process.env.DB_PORT || '5432'),
        database: process.env.DB_NAME
      };

      // Start lease renewal
      this.startLeaseRenewal(result.data.lease_id, result.data.lease_duration);

      return credentials;

    } catch (error) {
      console.error('Failed to get database credentials:', error);
      throw error;
    }
  }

  startLeaseRenewal(leaseId, leaseDuration) {
    const renewalInterval = Math.max(60000, (leaseDuration * 1000) / 2);

    const renewalTimer = setInterval(async () => {
      try {
        await this.vault.write('sys/leases/renew', {
          lease_id: leaseId
        });
        console.log('Database lease renewed');
      } catch (error) {
        console.error('Failed to renew database lease:', error);
        clearInterval(renewalTimer);
      }
    }, renewalInterval);

    // Store timer for cleanup
    this.leaseTimers = this.leaseTimers || new Map();
    this.leaseTimers.set(leaseId, renewalTimer);
  }

  async encryptData(plaintext) {
    try {
      const result = await this.vault.write('transit/encrypt/main-key', {
        plaintext: Buffer.from(plaintext).toString('base64')
      });

      return result.data.ciphertext;

    } catch (error) {
      console.error('Failed to encrypt data:', error);
      throw error;
    }
  }

  async decryptData(ciphertext) {
    try {
      const result = await this.vault.write('transit/decrypt/main-key', {
        ciphertext: ciphertext
      });

      return Buffer.from(result.data.plaintext, 'base64').toString();

    } catch (error) {
      console.error('Failed to decrypt data:', error);
      throw error;
    }
  }

  async generateCertificate(commonName) {
    try {
      const result = await this.vault.write('pki_int/issue/server', {
        common_name: commonName,
        ttl: '720h'
      });

      return {
        certificate: result.data.certificate,
        privateKey: result.data.private_key,
        serialNumber: result.data.serial_number,
        caChain: result.data.ca_chain
      };

    } catch (error) {
      console.error('Failed to generate certificate:', error);
      throw error;
    }
  }
}

module.exports = VaultService;
```

#### 3. Database Service with Vault Integration

```javascript
const { Pool } = require('pg');
const VaultService = require('./VaultService');

class DatabaseService {
  constructor() {
    this.pool = null;
    this.vaultService = new VaultService();
    this.credentials = null;
  }

  async initialize() {
    try {
      this.credentials = await this.vaultService.getDatabaseCredentials('readwrite');

      this.pool = new Pool({
        host: this.credentials.host,
        port: this.credentials.port,
        database: this.credentials.database,
        user: this.credentials.username,
        password: this.credentials.password,
        ssl: { rejectUnauthorized: false },
        max: 20,
        idleTimeoutMillis: 30000,
        connectionTimeoutMillis: 2000
      });

      console.log('Database connection pool initialized');

    } catch (error) {
      console.error('Failed to initialize database:', error);
      throw error;
    }
  }

  async query(text, params = []) {
    if (!this.pool) {
      throw new Error('Database not initialized');
    }

    const client = await this.pool.connect();

    try {
      const result = await client.query(text, params);
      return result.rows;

    } catch (error) {
      console.error('Database query failed:', error);
      throw error;

    } finally {
      client.release();
    }
  }

  async transaction(callback) {
    if (!this.pool) {
      throw new Error('Database not initialized');
    }

    const client = await this.pool.connect();

    try {
      await client.query('BEGIN');

      const result = await callback(client);

      await client.query('COMMIT');
      return result;

    } catch (error) {
      await client.query('ROLLBACK');
      console.error('Transaction failed:', error);
      throw error;

    } finally {
      client.release();
    }
  }

  async createUser(userData) {
    // Encrypt sensitive data
    const encryptedEmail = await this.vaultService.encryptData(userData.email);
    const encryptedSSN = await this.vaultService.encryptData(userData.ssn);

    const query = `
      INSERT INTO users (username, encrypted_email, encrypted_ssn, created_at)
      VALUES ($1, $2, $3, $4)
      RETURNING id, username, created_at
    `;

    const result = await this.query(query, [
      userData.username,
      encryptedEmail,
      encryptedSSN,
      new Date()
    ]);

    return result[0];
  }

  async getUserById(id) {
    const query = `
      SELECT id, username, encrypted_email, encrypted_ssn, created_at
      FROM users
      WHERE id = $1
    `;

    const result = await this.query(query, [id]);

    if (result.length === 0) {
      return null;
    }

    const user = result[0];

    // Decrypt sensitive data
    user.email = await this.vaultService.decryptData(user.encrypted_email);
    user.ssn = await this.vaultService.decryptData(user.encrypted_ssn);

    // Remove encrypted fields
    delete user.encrypted_email;
    delete user.encrypted_ssn;

    return user;
  }

  async close() {
    if (this.pool) {
      await this.pool.end();
      console.log('Database connection pool closed');
    }
  }
}

module.exports = DatabaseService;
```

#### 4. Express.js Application

```javascript
const express = require('express');
const helmet = require('helmet');
const compression = require('compression');
const jwt = require('jsonwebtoken');

const VaultService = require('./VaultService');
const DatabaseService = require('./DatabaseService');

const app = express();
const PORT = process.env.PORT || 3000;

// Middleware
app.use(helmet());
app.use(compression());
app.use(express.json());

// Initialize services
let vaultService;
let dbService;

async function initializeServices() {
  try {
    vaultService = new VaultService();

    // Get application configuration from Vault
    const config = await vaultService.getSecret('myapp/config');

    // Set environment variables from Vault
    process.env.JWT_SECRET = config.jwt_secret;
    process.env.API_KEY = config.api_key;

    // Initialize database
    dbService = new DatabaseService();
    await dbService.initialize();

    console.log('Services initialized successfully');

  } catch (error) {
    console.error('Failed to initialize services:', error);
    process.exit(1);
  }
}

// Authentication middleware
function authenticateToken(req, res, next) {
  const authHeader = req.headers['authorization'];
  const token = authHeader && authHeader.split(' ')[1];

  if (!token) {
    return res.status(401).json({ error: 'Access token required' });
  }

  jwt.verify(token, process.env.JWT_SECRET, (err, user) => {
    if (err) {
      return res.status(403).json({ error: 'Invalid token' });
    }
    req.user = user;
    next();
  });
}

// Routes
app.post('/auth/login', async (req, res) => {
  try {
    const { username, password } = req.body;

    // Validate credentials against database
    const users = await dbService.query(
      'SELECT id, username FROM users WHERE username = $1 AND password_hash = $2',
      [username, password] // In real app, hash the password
    );

    if (users.length === 0) {
      return res.status(401).json({ error: 'Invalid credentials' });
    }

    const user = users[0];

    // Generate JWT token
    const token = jwt.sign(
      { id: user.id, username: user.username },
      process.env.JWT_SECRET,
      { expiresIn: '1h' }
    );

    res.json({ token });

  } catch (error) {
    console.error('Login failed:', error);
    res.status(500).json({ error: 'Internal server error' });
  }
});

app.get('/users/:id', authenticateToken, async (req, res) => {
  try {
    const userId = parseInt(req.params.id);

    if (req.user.id !== userId) {
      return res.status(403).json({ error: 'Access denied' });
    }

    const user = await dbService.getUserById(userId);

    if (!user) {
      return res.status(404).json({ error: 'User not found' });
    }

    res.json(user);

  } catch (error) {
    console.error('Failed to get user:', error);
    res.status(500).json({ error: 'Internal server error' });
  }
});

app.post('/users', async (req, res) => {
  try {
    const userData = req.body;

    // Validate input
    if (!userData.username || !userData.email) {
      return res.status(400).json({ error: 'Username and email required' });
    }

    const user = await dbService.createUser(userData);
    res.status(201).json(user);

  } catch (error) {
    console.error('Failed to create user:', error);
    res.status(500).json({ error: 'Internal server error' });
  }
});

// Health check endpoint
app.get('/health', async (req, res) => {
  try {
    // Check database connectivity
    await dbService.query('SELECT 1');

    // Check Vault connectivity
    await vaultService.getSecret('myapp/config');

    res.json({
      status: 'healthy',
      timestamp: new Date().toISOString(),
      services: {
        database: 'connected',
        vault: 'connected'
      }
    });

  } catch (error) {
    console.error('Health check failed:', error);
    res.status(503).json({
      status: 'unhealthy',
      error: error.message
    });
  }
});

// Graceful shutdown
process.on('SIGTERM', async () => {
  console.log('Received SIGTERM, shutting down gracefully');

  try {
    if (dbService) {
      await dbService.close();
    }
  } catch (error) {
    console.error('Error during shutdown:', error);
  }

  process.exit(0);
});

// Start server
async function startServer() {
  await initializeServices();

  app.listen(PORT, () => {
    console.log(`Server running on port ${PORT}`);
  });
}

startServer().catch(error => {
  console.error('Failed to start server:', error);
  process.exit(1);
});
```

---

## Python Integration

### Flask Application with Vault

#### 1. Dependencies

```txt
Flask==2.3.0
hvac==2.1.0
psycopg2-binary==2.9.6
redis==4.5.0
PyJWT==2.7.0
cryptography==41.0.0
python-dotenv==1.0.0
```

#### 2. Vault Client

```python
import os
import hvac
import json
import time
import threading
from typing import Dict, Any, Optional, List
from functools import lru_cache
from cryptography.fernet import Fernet
import base64

class VaultClient:
    def __init__(self):
        self.client = hvac.Client(
            url=os.getenv('VAULT_ADDR', 'https://vault.example.com'),
            token=os.getenv('VAULT_TOKEN')
        )
        self._lease_renewal_threads: Dict[str, threading.Thread] = {}
        self._cache: Dict[str, Dict[str, Any]] = {}
        self._cache_timeout = 300  # 5 minutes

    def get_secret(self, path: str, mount_point: str = 'secret') -> Dict[str, Any]:
        """Get secret from KV store with caching"""
        cache_key = f"{mount_point}:{path}"

        # Check cache
        if cache_key in self._cache:
            cached_data = self._cache[cache_key]
            if time.time() - cached_data['timestamp'] < self._cache_timeout:
                return cached_data['data']

        try:
            response = self.client.secrets.kv.v2.read_secret_version(
                path=path,
                mount_point=mount_point
            )

            if not response or 'data' not in response:
                raise Exception(f"Secret not found: {path}")

            data = response['data']['data']

            # Cache the result
            self._cache[cache_key] = {
                'data': data,
                'timestamp': time.time()
            }

            return data

        except Exception as e:
            raise Exception(f"Failed to get secret {path}: {str(e)}")

    def get_database_credentials(self, role: str = 'readwrite') -> Dict[str, str]:
        """Get dynamic database credentials"""
        try:
            response = self.client.read(f'database/creds/{role}')

            if not response or 'data' not in response:
                raise Exception("Failed to get database credentials")

            data = response['data']

            credentials = {
                'username': data['username'],
                'password': data['password'],
                'host': os.getenv('DB_HOST', 'localhost'),
                'port': int(os.getenv('DB_PORT', '5432')),
                'database': os.getenv('DB_NAME', 'myapp')
            }

            # Start lease renewal
            lease_id = data['lease_id']
            lease_duration = data['lease_duration']
            self._start_lease_renewal(lease_id, lease_duration)

            return credentials

        except Exception as e:
            raise Exception(f"Failed to get database credentials: {str(e)}")

    def _start_lease_renewal(self, lease_id: str, lease_duration: int):
        """Start background thread to renew lease"""
        def renew_lease():
            while True:
                try:
                    sleep_time = max(60, lease_duration // 2)
                    time.sleep(sleep_time)

                    self.client.sys.renew_lease(lease_id)
                    print(f"Lease {lease_id} renewed")

                except Exception as e:
                    print(f"Failed to renew lease {lease_id}: {str(e)}")
                    break

        thread = threading.Thread(target=renew_lease, daemon=True)
        thread.start()

        self._lease_renewal_threads[lease_id] = thread

    def encrypt_data(self, plaintext: str, key_name: str = 'main-key') -> str:
        """Encrypt data using Transit engine"""
        try:
            response = self.client.write(f'transit/encrypt/{key_name}', plaintext=plaintext)

            if not response or 'data' not in response:
                raise Exception("Failed to encrypt data")

            return response['data']['ciphertext']

        except Exception as e:
            raise Exception(f"Failed to encrypt data: {str(e)}")

    def decrypt_data(self, ciphertext: str, key_name: str = 'main-key') -> str:
        """Decrypt data using Transit engine"""
        try:
            response = self.client.write(f'transit/decrypt/{key_name}', ciphertext=ciphertext)

            if not response or 'data' not in response:
                raise Exception("Failed to decrypt data")

            return response['data']['plaintext']

        except Exception as e:
            raise Exception(f"Failed to decrypt data: {str(e)}")

    def generate_certificate(self, common_name: str, role: str = 'server') -> Dict[str, str]:
        """Generate certificate using PKI engine"""
        try:
            response = self.client.write(f'pki_int/issue/{role}',
                common_name=common_name,
                ttl='720h'
            )

            if not response or 'data' not in response:
                raise Exception("Failed to generate certificate")

            data = response['data']

            return {
                'certificate': data['certificate'],
                'private_key': data['private_key'],
                'serial_number': data['serial_number'],
                'ca_chain': data.get('ca_chain', '')
            }

        except Exception as e:
            raise Exception(f"Failed to generate certificate: {str(e)}")

    def put_secret(self, path: str, data: Dict[str, Any], mount_point: str = 'secret'):
        """Store secret in KV store"""
        try:
            self.client.secrets.kv.v2.create_or_update_secret(
                path=path,
                secret=data,
                mount_point=mount_point
            )

            # Invalidate cache
            cache_key = f"{mount_point}:{path}"
            self._cache.pop(cache_key, None)

            return True

        except Exception as e:
            raise Exception(f"Failed to store secret {path}: {str(e)}")

    def clear_cache(self):
        """Clear the secret cache"""
        self._cache.clear()

# Global instance
vault_client = VaultClient()
```

#### 3. Database Service

```python
import psycopg2
import psycopg2.pool
from contextlib import contextmanager
from typing import List, Dict, Any, Optional
from .vault_client import vault_client

class DatabaseService:
    def __init__(self):
        self.pool: Optional[psycopg2.pool.SimpleConnectionPool] = None
        self.credentials: Optional[Dict[str, str]] = None

    async def initialize(self):
        """Initialize database connection pool with Vault credentials"""
        try:
            self.credentials = vault_client.get_database_credentials('readwrite')

            self.pool = psycopg2.pool.SimpleConnectionPool(
                minconn=5,
                maxconn=20,
                host=self.credentials['host'],
                port=self.credentials['port'],
                database=self.credentials['database'],
                user=self.credentials['username'],
                password=self.credentials['password'],
                sslmode='require'
            )

            print("Database connection pool initialized")

        except Exception as e:
            raise Exception(f"Failed to initialize database: {str(e)}")

    @contextmanager
    def get_connection(self):
        """Get database connection from pool"""
        if not self.pool:
            raise Exception("Database not initialized")

        conn = None
        try:
            conn = self.pool.getconn()
            yield conn
        finally:
            if conn:
                self.pool.putconn(conn)

    async def execute_query(self, query: str, params: tuple = None) -> List[Dict[str, Any]]:
        """Execute database query"""
        with self.get_connection() as conn:
            with conn.cursor() as cursor:
                cursor.execute(query, params)

                if cursor.description:
                    columns = [desc[0] for desc in cursor.description]
                    return [dict(zip(columns, row)) for row in cursor.fetchall()]

                return []

    async def execute_transaction(self, queries: List[tuple]) -> bool:
        """Execute multiple queries in a transaction"""
        with self.get_connection() as conn:
            try:
                with conn.cursor() as cursor:
                    cursor.execute("BEGIN")

                    for query, params in queries:
                        cursor.execute(query, params)

                    cursor.execute("COMMIT")
                    return True

            except Exception as e:
                conn.rollback()
                raise Exception(f"Transaction failed: {str(e)}")

    async def create_user(self, user_data: Dict[str, Any]) -> Dict[str, Any]:
        """Create user with encrypted sensitive data"""
        try:
            # Encrypt sensitive data
            encrypted_email = vault_client.encrypt_data(user_data['email'])
            encrypted_ssn = vault_client.encrypt_data(user_data['ssn'])

            query = """
                INSERT INTO users (username, encrypted_email, encrypted_ssn, created_at)
                VALUES (%s, %s, %s, NOW())
                RETURNING id, username, created_at
            """

            result = await self.execute_query(query, (
                user_data['username'],
                encrypted_email,
                encrypted_ssn
            ))

            return result[0] if result else None

        except Exception as e:
            raise Exception(f"Failed to create user: {str(e)}")

    async def get_user_by_id(self, user_id: int) -> Optional[Dict[str, Any]]:
        """Get user by ID with decrypted sensitive data"""
        try:
            query = """
                SELECT id, username, encrypted_email, encrypted_ssn, created_at
                FROM users
                WHERE id = %s
            """

            result = await self.execute_query(query, (user_id,))

            if not result:
                return None

            user = result[0]

            # Decrypt sensitive data
            user['email'] = vault_client.decrypt_data(user['encrypted_email'])
            user['ssn'] = vault_client.decrypt_data(user['encrypted_ssn'])

            # Remove encrypted fields
            del user['encrypted_email']
            del user['encrypted_ssn']

            return user

        except Exception as e:
            raise Exception(f"Failed to get user: {str(e)}")

    async def close(self):
        """Close database connection pool"""
        if self.pool:
            self.pool.closeall()
            print("Database connection pool closed")

# Global instance
db_service = DatabaseService()
```

#### 4. Flask Application

```python
from flask import Flask, request, jsonify, g
from flask_cors import CORS
import jwt
import asyncio
from datetime import datetime, timedelta
from functools import wraps
import os

from .vault_client import vault_client
from .database_service import db_service

app = Flask(__name__)
CORS(app)

# Get configuration from Vault
config = vault_client.get_secret('myapp/config')
app.config.update(config)

# JWT configuration
JWT_SECRET = config.get('jwt_secret')
JWT_ALGORITHM = 'HS256'
JWT_EXPIRATION = 3600  # 1 hour

def token_required(f):
    @wraps(f)
    def decorated_function(*args, **kwargs):
        token = request.headers.get('Authorization')

        if not token:
            return jsonify({'error': 'Token required'}), 401

        try:
            # Remove 'Bearer ' prefix
            token = token.replace('Bearer ', '')
            payload = jwt.decode(token, JWT_SECRET, algorithms=[JWT_ALGORITHM])

            # Add user to request context
            g.user = payload

        except jwt.ExpiredSignatureError:
            return jsonify({'error': 'Token expired'}), 401
        except jwt.InvalidTokenError:
            return jsonify({'error': 'Invalid token'}), 401

        return f(*args, **kwargs)

    return decorated_function

@app.route('/auth/login', methods=['POST'])
def login():
    """Authenticate user and return JWT token"""
    try:
        data = request.get_json()

        if not data or not data.get('username') or not data.get('password'):
            return jsonify({'error': 'Username and password required'}), 400

        # In a real application, validate credentials against database
        # For demo purposes, using simple validation
        if data['username'] == 'admin' and data['password'] == 'password':
            token = jwt.encode({
                'username': data['username'],
                'exp': datetime.utcnow() + timedelta(seconds=JWT_EXPIRATION)
            }, JWT_SECRET, algorithm=JWT_ALGORITHM)

            return jsonify({'token': token})

        return jsonify({'error': 'Invalid credentials'}), 401

    except Exception as e:
        app.logger.error(f'Login failed: {str(e)}')
        return jsonify({'error': 'Internal server error'}), 500

@app.route('/users', methods=['POST'])
@token_required
def create_user():
    """Create a new user"""
    try:
        data = request.get_json()

        if not data or not data.get('username') or not data.get('email'):
            return jsonify({'error': 'Username and email required'}), 400

        # Add SSN if provided (for demo)
        if 'ssn' not in data:
            data['ssn'] = '123-45-6789'  # Demo value

        user = asyncio.run(db_service.create_user(data))

        return jsonify({
            'id': user['id'],
            'username': user['username'],
            'created_at': user['created_at'].isoformat()
        }), 201

    except Exception as e:
        app.logger.error(f'Create user failed: {str(e)}')
        return jsonify({'error': 'Internal server error'}), 500

@app.route('/users/<int:user_id>', methods=['GET'])
@token_required
def get_user(user_id):
    """Get user by ID"""
    try:
        # Check if user can access this resource
        if g.user.get('username') != 'admin' and g.user.get('id') != user_id:
            return jsonify({'error': 'Access denied'}), 403

        user = asyncio.run(db_service.get_user_by_id(user_id))

        if not user:
            return jsonify({'error': 'User not found'}), 404

        return jsonify(user)

    except Exception as e:
        app.logger.error(f'Get user failed: {str(e)}')
        return jsonify({'error': 'Internal server error'}), 500

@app.route('/health', methods=['GET'])
def health_check():
    """Health check endpoint"""
    try:
        # Check database connectivity
        asyncio.run(db_service.execute_query('SELECT 1'))

        # Check Vault connectivity
        vault_client.get_secret('myapp/config')

        return jsonify({
            'status': 'healthy',
            'timestamp': datetime.utcnow().isoformat(),
            'services': {
                'database': 'connected',
                'vault': 'connected'
            }
        })

    except Exception as e:
        app.logger.error(f'Health check failed: {str(e)}')
        return jsonify({
            'status': 'unhealthy',
            'error': str(e)
        }), 503

@app.route('/certificates', methods=['POST'])
@token_required
def generate_certificate():
    """Generate SSL certificate"""
    try:
        data = request.get_json()

        if not data or not data.get('common_name'):
            return jsonify({'error': 'Common name required'}), 400

        cert_bundle = vault_client.generate_certificate(data['common_name'])

        return jsonify({
            'serial_number': cert_bundle['serial_number'],
            'certificate': cert_bundle['certificate'][:100] + '...',  # Truncate for display
            'expires': '720 hours from now'
        })

    except Exception as e:
        app.logger.error(f'Certificate generation failed: {str(e)}')
        return jsonify({'error': 'Internal server error'}), 500

if __name__ == '__main__':
    # Initialize database service
    asyncio.run(db_service.initialize())

    app.run(
        host='0.0.0.0',
        port=int(os.getenv('PORT', 5000)),
        debug=os.getenv('FLASK_ENV') == 'development'
    )
```

---

## Go Integration

### Gin Web Framework with Vault

#### 1. Dependencies

```go
module myapp

go 1.19

require (
    github.com/gin-gonic/gin v1.9.0
    github.com/hashicorp/vault/api v1.9.0
    github.com/lib/pq v1.10.7
    github.com/golang-jwt/jwt/v5 v5.0.0
    github.com/google/uuid v1.3.0
)
```

#### 2. Vault Client

```go
package vault

import (
    "context"
    "crypto/tls"
    "encoding/base64"
    "encoding/json"
    "fmt"
    "os"
    "sync"
    "time"

    vault "github.com/hashicorp/vault/api"
)

type Client struct {
    client     *vault.Client
    cache      map[string]cacheEntry
    cacheMutex sync.RWMutex
    cacheTTL   time.Duration
}

type cacheEntry struct {
    data      interface{}
    timestamp time.Time
}

type DatabaseCredentials struct {
    Username string `json:"username"`
    Password string `json:"password"`
    Host     string `json:"host"`
    Port     int    `json:"port"`
    Database string `json:"database"`
}

type CertificateBundle struct {
    Certificate string `json:"certificate"`
    PrivateKey  string `json:"private_key"`
    SerialNumber string `json:"serial_number"`
    CAChain     string `json:"ca_chain"`
}

func NewClient() (*Client, error) {
    config := vault.DefaultConfig()

    // Configure TLS
    config.ConfigureTLS(&tls.Config{
        InsecureSkipVerify: os.Getenv("VAULT_SKIP_VERIFY") == "true",
    })

    client, err := vault.NewClient(config)
    if err != nil {
        return nil, fmt.Errorf("failed to create vault client: %w", err)
    }

    // Set token
    client.SetToken(os.Getenv("VAULT_TOKEN"))

    return &Client{
        client:   client,
        cache:    make(map[string]cacheEntry),
        cacheTTL: 5 * time.Minute,
    }, nil
}

func (c *Client) GetSecret(path string) (map[string]interface{}, error) {
    return c.GetSecretWithMount(path, "secret")
}

func (c *Client) GetSecretWithMount(path, mount string) (map[string]interface{}, error) {
    cacheKey := fmt.Sprintf("%s:%s", mount, path)

    // Check cache
    c.cacheMutex.RLock()
    if entry, exists := c.cache[cacheKey]; exists {
        if time.Since(entry.timestamp) < c.cacheTTL {
            c.cacheMutex.RUnlock()
            return entry.data.(map[string]interface{}), nil
        }
    }
    c.cacheMutex.RUnlock()

    // Fetch from Vault
    secret, err := c.client.KVv2(mount).Get(context.Background(), path)
    if err != nil {
        return nil, fmt.Errorf("failed to get secret %s: %w", path, err)
    }

    if secret == nil || secret.Data == nil {
        return nil, fmt.Errorf("secret not found: %s", path)
    }

    // Cache the result
    c.cacheMutex.Lock()
    c.cache[cacheKey] = cacheEntry{
        data:      secret.Data,
        timestamp: time.Now(),
    }
    c.cacheMutex.Unlock()

    return secret.Data, nil
}

func (c *Client) GetDatabaseCredentials(role string) (*DatabaseCredentials, error) {
    if role == "" {
        role = "readwrite"
    }

    secret, err := c.client.Logical().Read(fmt.Sprintf("database/creds/%s", role))
    if err != nil {
        return nil, fmt.Errorf("failed to get database credentials: %w", err)
    }

    if secret == nil || secret.Data == nil {
        return nil, fmt.Errorf("database credentials not found")
    }

    data := secret.Data

    credentials := &DatabaseCredentials{
        Username: data["username"].(string),
        Password: data["password"].(string),
        Host:     os.Getenv("DB_HOST"),
        Database: os.Getenv("DB_NAME"),
    }

    if port, ok := data["port"].(json.Number); ok {
        if p, err := port.Int64(); err == nil {
            credentials.Port = int(p)
        }
    } else {
        credentials.Port = 5432
    }

    // Start lease renewal
    if leaseID, ok := data["lease_id"].(string); ok {
        if leaseDuration, ok := data["lease_duration"].(json.Number); ok {
            if duration, err := leaseDuration.Int64(); err == nil {
                go c.renewLease(leaseID, duration)
            }
        }
    }

    return credentials, nil
}

func (c *Client) renewLease(leaseID string, duration int64) {
    ticker := time.NewTicker(time.Duration(duration/2) * time.Second)
    defer ticker.Stop()

    for range ticker.C {
        _, err := c.client.Sys().RenewLease(context.Background(), leaseID)
        if err != nil {
            fmt.Printf("Failed to renew lease %s: %v\n", leaseID, err)
            return
        }
        fmt.Printf("Lease %s renewed\n", leaseID)
    }
}

func (c *Client) EncryptData(plaintext string) (string, error) {
    return c.EncryptDataWithKey(plaintext, "main-key")
}

func (c *Client) EncryptDataWithKey(plaintext, keyName string) (string, error) {
    encodedPlaintext := base64.StdEncoding.EncodeToString([]byte(plaintext))

    secret, err := c.client.Logical().Write(fmt.Sprintf("transit/encrypt/%s", keyName), map[string]interface{}{
        "plaintext": encodedPlaintext,
    })
    if err != nil {
        return "", fmt.Errorf("failed to encrypt data: %w", err)
    }

    if secret == nil || secret.Data == nil {
        return "", fmt.Errorf("encryption failed: no data returned")
    }

    ciphertext, ok := secret.Data["ciphertext"].(string)
    if !ok {
        return "", fmt.Errorf("encryption failed: invalid response")
    }

    return ciphertext, nil
}

func (c *Client) DecryptData(ciphertext string) (string, error) {
    return c.DecryptDataWithKey(ciphertext, "main-key")
}

func (c *Client) DecryptDataWithKey(ciphertext, keyName string) (string, error) {
    secret, err := c.client.Logical().Write(fmt.Sprintf("transit/decrypt/%s", keyName), map[string]interface{}{
        "ciphertext": ciphertext,
    })
    if err != nil {
        return "", fmt.Errorf("failed to decrypt data: %w", err)
    }

    if secret == nil || secret.Data == nil {
        return "", fmt.Errorf("decryption failed: no data returned")
    }

    plaintext, ok := secret.Data["plaintext"].(string)
    if !ok {
        return "", fmt.Errorf("decryption failed: invalid response")
    }

    decoded, err := base64.StdEncoding.DecodeString(plaintext)
    if err != nil {
        return "", fmt.Errorf("failed to decode plaintext: %w", err)
    }

    return string(decoded), nil
}

func (c *Client) GenerateCertificate(commonName string) (*CertificateBundle, error) {
    return c.GenerateCertificateWithRole(commonName, "server")
}

func (c *Client) GenerateCertificateWithRole(commonName, role string) (*CertificateBundle, error) {
    secret, err := c.client.Logical().Write(fmt.Sprintf("pki_int/issue/%s", role), map[string]interface{}{
        "common_name": commonName,
        "ttl":         "720h",
    })
    if err != nil {
        return nil, fmt.Errorf("failed to generate certificate: %w", err)
    }

    if secret == nil || secret.Data == nil {
        return nil, fmt.Errorf("certificate generation failed: no data returned")
    }

    data := secret.Data

    bundle := &CertificateBundle{
        SerialNumber: data["serial_number"].(string),
    }

    if cert, ok := data["certificate"].(string); ok {
        bundle.Certificate = cert
    }

    if key, ok := data["private_key"].(string); ok {
        bundle.PrivateKey = key
    }

    if chain, ok := data["ca_chain"].(string); ok {
        bundle.CAChain = chain
    }

    return bundle, nil
}

func (c *Client) PutSecret(path string, data map[string]interface{}) error {
    return c.PutSecretWithMount(path, data, "secret")
}

func (c *Client) PutSecretWithMount(path string, data map[string]interface{}, mount string) error {
    _, err := c.client.KVv2(mount).Put(context.Background(), path, data)
    if err != nil {
        return fmt.Errorf("failed to store secret %s: %w", path, err)
    }

    // Invalidate cache
    cacheKey := fmt.Sprintf("%s:%s", mount, path)
    c.cacheMutex.Lock()
    delete(c.cache, cacheKey)
    c.cacheMutex.Unlock()

    return nil
}

func (c *Client) ClearCache() {
    c.cacheMutex.Lock()
    defer c.cacheMutex.Unlock()
    c.cache = make(map[string]cacheEntry)
}

// Global instance
var DefaultClient *Client

func init() {
    client, err := NewClient()
    if err != nil {
        panic(fmt.Sprintf("Failed to initialize Vault client: %v", err))
    }
    DefaultClient = client
}
```

#### 3. Database Service

```go
package database

import (
    "context"
    "database/sql"
    "fmt"
    "time"

    _ "github.com/lib/pq"
    "myapp/vault"
)

type Service struct {
    db   *sql.DB
    creds *vault.DatabaseCredentials
}

type User struct {
    ID        int       `json:"id"`
    Username  string    `json:"username"`
    Email     string    `json:"email"`
    SSN       string    `json:"ssn"`
    CreatedAt time.Time `json:"created_at"`
}

func NewService() (*Service, error) {
    creds, err := vault.DefaultClient.GetDatabaseCredentials("readwrite")
    if err != nil {
        return nil, fmt.Errorf("failed to get database credentials: %w", err)
    }

    connStr := fmt.Sprintf("host=%s port=%d user=%s password=%s dbname=%s sslmode=require",
        creds.Host, creds.Port, creds.Username, creds.Password, creds.Database)

    db, err := sql.Open("postgres", connStr)
    if err != nil {
        return nil, fmt.Errorf("failed to open database connection: %w", err)
    }

    // Configure connection pool
    db.SetMaxOpenConns(25)
    db.SetMaxIdleConns(5)
    db.SetConnMaxLifetime(5 * time.Minute)

    // Test connection
    if err := db.Ping(); err != nil {
        return nil, fmt.Errorf("failed to ping database: %w", err)
    }

    return &Service{
        db:    db,
        creds: creds,
    }, nil
}

func (s *Service) Close() error {
    if s.db != nil {
        return s.db.Close()
    }
    return nil
}

func (s *Service) CreateUser(ctx context.Context, username, email, ssn string) (*User, error) {
    // Encrypt sensitive data
    encryptedEmail, err := vault.DefaultClient.EncryptData(email)
    if err != nil {
        return nil, fmt.Errorf("failed to encrypt email: %w", err)
    }

    encryptedSSN, err := vault.DefaultClient.EncryptData(ssn)
    if err != nil {
        return nil, fmt.Errorf("failed to encrypt SSN: %w", err)
    }

    query := `
        INSERT INTO users (username, encrypted_email, encrypted_ssn, created_at)
        VALUES ($1, $2, $3, $4)
        RETURNING id, username, created_at`

    var user User
    err = s.db.QueryRowContext(ctx, query,
        username, encryptedEmail, encryptedSSN, time.Now()).Scan(
        &user.ID, &user.Username, &user.CreatedAt)

    if err != nil {
        return nil, fmt.Errorf("failed to create user: %w", err)
    }

    user.Email = email
    user.SSN = ssn

    return &user, nil
}

func (s *Service) GetUserByID(ctx context.Context, id int) (*User, error) {
    query := `
        SELECT id, username, encrypted_email, encrypted_ssn, created_at
        FROM users WHERE id = $1`

    var user User
    var encryptedEmail, encryptedSSN string

    err := s.db.QueryRowContext(ctx, query, id).Scan(
        &user.ID, &user.Username, &encryptedEmail, &encryptedSSN, &user.CreatedAt)

    if err != nil {
        if err == sql.ErrNoRows {
            return nil, fmt.Errorf("user not found")
        }
        return nil, fmt.Errorf("failed to get user: %w", err)
    }

    // Decrypt sensitive data
    user.Email, err = vault.DefaultClient.DecryptData(encryptedEmail)
    if err != nil {
        return nil, fmt.Errorf("failed to decrypt email: %w", err)
    }

    user.SSN, err = vault.DefaultClient.DecryptData(encryptedSSN)
    if err != nil {
        return nil, fmt.Errorf("failed to decrypt SSN: %w", err)
    }

    return &user, nil
}

func (s *Service) ExecuteQuery(ctx context.Context, query string, args ...interface{}) ([]map[string]interface{}, error) {
    rows, err := s.db.QueryContext(ctx, query, args...)
    if err != nil {
        return nil, fmt.Errorf("failed to execute query: %w", err)
    }
    defer rows.Close()

    columns, err := rows.Columns()
    if err != nil {
        return nil, fmt.Errorf("failed to get columns: %w", err)
    }

    var results []map[string]interface{}

    for rows.Next() {
        values := make([]interface{}, len(columns))
        valuePtrs := make([]interface{}, len(columns))

        for i := range values {
            valuePtrs[i] = &values[i]
        }

        if err := rows.Scan(valuePtrs...); err != nil {
            return nil, fmt.Errorf("failed to scan row: %w", err)
        }

        row := make(map[string]interface{})
        for i, col := range columns {
            val := values[i]

            // Handle different data types
            if b, ok := val.([]byte); ok {
                val = string(b)
            }

            row[col] = val
        }

        results = append(results, row)
    }

    return results, nil
}