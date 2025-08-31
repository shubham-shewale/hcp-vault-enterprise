# HCP Vault Enterprise Implementation Guide

This repository contains a complete enterprise-grade HashiCorp Cloud Platform (HCP) Vault implementation with comprehensive security, compliance, and operational features.

## Table of Contents

1. [Architecture Overview](#architecture-overview)
2. [Prerequisites](#prerequisites)
3. [Quick Start](#quick-start)
4. [Detailed Configuration](#detailed-configuration)
5. [Deployment Guide](#deployment-guide)
6. [Post-Deployment Configuration](#post-deployment-configuration)
7. [Integration Examples](#integration-examples)
8. [Monitoring and Alerting](#monitoring-and-alerting)
9. [Backup and Recovery](#backup-and-recovery)
10. [Troubleshooting](#troubleshooting)
11. [Security Best Practices](#security-best-practices)
12. [Performance Optimization](#performance-optimization)
13. [Compliance and Auditing](#compliance-and-auditing)

## Architecture Overview

The implementation follows a hub-and-spoke architecture with HCP Vault as the central secrets management platform:

### Core Components

- **HCP Vault Cluster**: Managed Vault service with enterprise features
- **Multi-region HA**: Primary/secondary region deployment for high availability
- **AWS Integration**: Native AWS services integration (IAM, RDS, CloudWatch)
- **Kubernetes Integration**: Service account and pod injection support
- **PCI-DSS Compliance**: Built-in compliance controls and audit logging

### Network Architecture

```mermaid
graph TB
    subgraph "HCP Cloud"
        HCP[HCP Vault Cluster<br/>us-east-1]
        HVN[HCP HVN<br/>172.25.16.0/20]
    end

    subgraph "AWS us-east-1 (Primary)"
        VPC1[VPC: 10.0.0.0/16]
        ALB1[Application Load Balancer<br/>with WAF]
        ASG1[Vault Agents ASG<br/>3-10 instances]
        TG1[Target Group<br/>Port 8200]
        RDS1[(AWS RDS<br/>PostgreSQL)]
    end

    subgraph "AWS eu-west-1 (Secondary)"
        VPC2[VPC: 10.1.0.0/16]
        ALB2[Application Load Balancer<br/>with WAF]
        ASG2[Vault Agents ASG<br/>3-10 instances]
        TG2[Target Group<br/>Port 8200]
        RDS2[(AWS RDS<br/>PostgreSQL)]
    end

    HCP --> HVN
    HVN --> VPC1
    HVN --> VPC2

    ALB1 --> TG1
    TG1 --> ASG1
    ASG1 --> RDS1

    ALB2 --> TG2
    TG2 --> ASG2
    ASG2 --> RDS2
```

### Security Layers

1. **Network Security**: VPC, Security Groups, NACLs
2. **Application Security**: WAF, TLS 1.3, Certificate Management
3. **Data Security**: Encryption at rest (KMS), in transit (TLS)
4. **Access Control**: IAM, RBAC, Policies
5. **Monitoring**: CloudWatch, CloudTrail, Audit Logs

## Features

### Secret Engines
- **KV v2**: Static secrets management (API keys, configuration)
- **Database**: Dynamic database credentials with automatic rotation
- **PKI**: Certificate management and automated renewal
- **Transit**: Encryption as a service for data protection

### Authentication Methods
- **AWS IAM**: EC2 instance and Lambda authentication
- **Kubernetes**: Service account token authentication
- **LDAP/AD**: Enterprise directory integration

### Security & Compliance
- **PCI-DSS**: Payment card industry compliance controls
- **Encryption**: End-to-end encryption with KMS integration
- **Audit Logging**: Comprehensive audit trails with CloudTrail
- **Access Control**: Role-based access control with least privilege

### Monitoring & Operations
- **CloudWatch**: Real-time monitoring and alerting
- **Auto Scaling**: Automatic scaling based on load
- **Backup & Recovery**: Automated backup procedures
- **Health Checks**: Comprehensive health monitoring

## Prerequisites

### Required Accounts and Permissions

#### AWS Account Setup
```bash
# Create IAM user with required permissions
aws iam create-user --user-name vault-admin

# Attach required policies
aws iam attach-user-policy --user-name vault-admin \
  --policy-arn arn:aws:iam::aws:policy/AdministratorAccess

# Create access keys
aws iam create-access-key --user-name vault-admin
```

#### HCP Account Setup
1. Sign up for [HashiCorp Cloud Platform](https://portal.cloud.hashicorp.com/)
2. Enable HCP Vault service
3. Create an organization and project
4. Generate API credentials:
   ```bash
   export HCP_CLIENT_ID="your-client-id"
   export HCP_CLIENT_SECRET="your-client-secret"
   ```

### Required Software

| Component | Version | Installation |
|-----------|---------|--------------|
| Terraform | ≥ 1.0.0 | [Download](https://www.terraform.io/downloads.html) |
| AWS CLI | ≥ 2.0.0 | [Install Guide](https://docs.aws.amazon.com/cli/latest/userguide/install-cliv2.html) |
| kubectl | ≥ 1.20.0 | [Install Guide](https://kubernetes.io/docs/tasks/tools/) |
| Vault CLI | ≥ 1.13.0 | [Download](https://www.vaultproject.io/downloads) |

### Network Requirements

- **VPC CIDR**: Minimum /16 (65,536 IPs)
- **HCP HVN CIDR**: /20 subnet within 172.25.16.0/20
- **DNS**: Route 53 hosted zone or custom DNS
- **Security Groups**: Allow inbound on ports 80, 443, 8200

### SSL Certificate Requirements

```bash
# Request ACM certificate
aws acm request-certificate \
  --domain-name vault.yourdomain.com \
  --validation-method DNS \
  --region us-east-1
```

## Quick Start

### 1. Environment Setup

```bash
# Clone repository
git clone <repository-url>
cd hcp-vault-enterprise

# Set environment variables
export AWS_REGION=us-east-1
export HCP_CLIENT_ID="your-client-id"
export HCP_CLIENT_SECRET="your-client-secret"

# Configure AWS CLI
aws configure
```

### 2. Configuration Files

Create `terraform.tfvars`:

```hcl
# Basic Configuration
aws_region              = "us-east-1"
cluster_id              = "prod-vault"
hvn_id                  = "prod-hvn"
vault_tier              = "standard"
vpc_cidr_block          = "10.0.0.0/16"
hvn_cidr_block          = "172.25.16.0/20"

# Certificate ARN (from ACM)
certificate_arn         = "arn:aws:acm:us-east-1:123456789012:certificate/12345678-1234-1234-1234-123456789012"

# Database Configuration
db_host                 = "prod-db.cluster-xyz.us-east-1.rds.amazonaws.com"
db_username             = "vault_admin"
db_password             = "super-secret-password"

# Authentication
admin_iam_arns          = ["arn:aws:iam::123456789012:user/vault-admin"]
developer_iam_arns      = ["arn:aws:iam::123456789012:role/developer-role"]

# Kubernetes (optional)
kubernetes_host         = "https://prod-cluster.eks.amazonaws.com"
kubernetes_cluster_ca_certificate = "LS0tLS1CRUdJTi..."
```

### 3. Initialize and Deploy

```bash
# Initialize Terraform
terraform init

# Validate configuration
terraform validate

# Plan deployment
terraform plan -out=tfplan

# Deploy infrastructure
terraform apply tfplan
```

### 4. Post-Deployment Setup

```bash
# Export Vault configuration
export VAULT_ADDR=$(terraform output vault_public_endpoint)
export VAULT_TOKEN=$(terraform output vault_admin_token)

# Verify Vault status
vault status

# Initialize secret engines
terraform apply -target=vault_mount.kv
terraform apply -target=vault_mount.database
terraform apply -target=vault_mount.pki
terraform apply -target=vault_mount.transit
```

## Detailed Configuration

### Core Configuration Files

#### terraform.tfvars (Complete Example)

```hcl
# ============================================================================
# AWS Configuration
# ============================================================================
aws_region              = "us-east-1"
aws_web_identity_token_file = ""
aws_role_arn           = ""

# ============================================================================
# HCP Vault Configuration
# ============================================================================
cluster_id              = "prod-vault-enterprise"
hvn_id                  = "prod-vault-hvn"
vault_tier              = "standard"
hvn_cidr_block          = "172.25.16.0/20"
vault_namespace         = "admin"

# ============================================================================
# Network Configuration
# ============================================================================
vpc_cidr_block          = "10.0.0.0/16"
availability_zones      = ["us-east-1a", "us-east-1b", "us-east-1c"]
private_subnets         = ["10.0.1.0/24", "10.0.2.0/24", "10.0.3.0/24"]
public_subnets          = ["10.0.101.0/24", "10.0.102.0/24", "10.0.103.0/24"]
environment             = "production"

# ============================================================================
# SSL/TLS Configuration
# ============================================================================
certificate_arn         = "arn:aws:acm:us-east-1:123456789012:certificate/12345678-1234-1234-1234-123456789012"
ssl_policy              = "ELBSecurityPolicy-TLS-1-2-2017-01"

# ============================================================================
# Database Configuration
# ============================================================================
db_engine               = "postgresql"
db_host                 = "prod-db.cluster-xyz.us-east-1.rds.amazonaws.com"
db_port                 = 5432
db_username             = "vault_admin"
db_password             = "super-secret-password-change-me"
db_name                 = "vault"

# ============================================================================
# Authentication Configuration
# ============================================================================
admin_iam_arns          = [
  "arn:aws:iam::123456789012:user/vault-admin",
  "arn:aws:iam::123456789012:role/vault-admin-role"
]

developer_iam_arns      = [
  "arn:aws:iam::123456789012:role/developer-role",
  "arn:aws:iam::123456789012:role/ci-cd-role"
]

kubernetes_host         = "https://prod-cluster.eks.amazonaws.com"
kubernetes_cluster_ca_certificate = "LS0tLS1CRUdJTi..."
kubernetes_client_certificate     = "LS0tLS1CRUdJTi..."
kubernetes_client_key             = "LS0tLS1CRUdJTi..."
kubernetes_namespaces             = ["default", "production", "staging"]

ldap_url                = "ldaps://ldap.company.com:636"
ldap_binddn             = "cn=vault,ou=service,dc=company,dc=com"
ldap_bindpass           = "ldap-service-password"
ldap_userdn             = "ou=users,dc=company,dc=com"
ldap_userattr           = "sAMAccountName"
ldap_groupdn            = "ou=groups,dc=company,dc=com"
ldap_groupattr          = "memberOf"
ldap_admin_group        = "Vault-Admins"
ldap_developer_group    = "Vault-Developers"

# ============================================================================
# Monitoring Configuration
# ============================================================================
enable_pci_dss          = true
log_retention_days      = 365
enable_encryption_in_transit = true
enable_encryption_at_rest    = true

# ============================================================================
# Multi-Region Configuration
# ============================================================================
enable_multi_region     = true
secondary_region        = "eu-west-1"

# ============================================================================
# Scaling Configuration
# ============================================================================
desired_capacity        = 3
max_size               = 10
min_size               = 2
instance_type          = "t3.medium"

# ============================================================================
# Security Configuration
# ============================================================================
allowed_ssh_cidr_blocks = [
  "10.0.0.0/8",    # Internal network
  "172.16.0.0/12", # VPC range
  "192.168.0.0/16" # Private networks
]

allowed_monitoring_cidr_blocks = [
  "10.0.0.0/8"     # Internal monitoring access
]
```

#### backend.tf (State Management)

```hcl
terraform {
  backend "s3" {
    bucket         = "hcp-vault-terraform-state-prod"
    key            = "hcp-vault-enterprise/terraform.tfstate"
    region         = "us-east-1"
    encrypt        = true
    dynamodb_table = "hcp-vault-terraform-locks-prod"
    kms_key_id     = "arn:aws:kms:us-east-1:123456789012:key/12345678-1234-1234-1234-123456789012"
  }
}
```

### Environment-Specific Configurations

#### Development Environment

```hcl
# dev/terraform.tfvars
cluster_id              = "dev-vault-enterprise"
vault_tier              = "starter"
vpc_cidr_block          = "10.100.0.0/16"
desired_capacity        = 1
max_size               = 3
min_size               = 1
instance_type          = "t3.small"
log_retention_days      = 30
enable_pci_dss          = false
```

#### Staging Environment

```hcl
# staging/terraform.tfvars
cluster_id              = "staging-vault-enterprise"
vault_tier              = "standard"
vpc_cidr_block          = "10.200.0.0/16"
desired_capacity        = 2
max_size               = 5
min_size               = 1
instance_type          = "t3.medium"
log_retention_days      = 90
enable_pci_dss          = true
```

#### Production Environment

```hcl
# prod/terraform.tfvars
cluster_id              = "prod-vault-enterprise"
vault_tier              = "plus"
vpc_cidr_block          = "10.0.0.0/16"
desired_capacity        = 3
max_size               = 10
min_size               = 2
instance_type          = "t3.large"
log_retention_days      = 365
enable_pci_dss          = true
enable_multi_region     = true
```

## Deployment Guide

### Phase 1: Infrastructure Setup

```bash
# 1. Initialize Terraform
terraform init

# 2. Validate configuration
terraform validate

# 3. Plan infrastructure deployment
terraform plan -out=infrastructure.tfplan

# 4. Deploy core infrastructure
terraform apply infrastructure.tfplan
```

### Phase 2: Vault Configuration

```bash
# 1. Configure Vault providers
export VAULT_ADDR=$(terraform output vault_public_endpoint)
export VAULT_TOKEN=$(terraform output vault_admin_token)

# 2. Enable audit logging
vault audit enable file file_path=/var/log/vault/audit.log

# 3. Configure secret engines
terraform apply -target=vault_mount.kv
terraform apply -target=vault_mount.database
terraform apply -target=vault_mount.pki
terraform apply -target=vault_mount.transit

# 4. Configure authentication methods
terraform apply -target=vault_auth_backend.aws
terraform apply -target=vault_auth_backend.kubernetes
terraform apply -target=vault_auth_backend.ldap
```

### Phase 3: Access Control Setup

```bash
# 1. Create policies
terraform apply -target=vault_policy.admin
terraform apply -target=vault_policy.developer
terraform apply -target=vault_policy.readonly

# 2. Configure auth backend roles
terraform apply -target=vault_aws_auth_backend_role.admin
terraform apply -target=vault_aws_auth_backend_role.developer
terraform apply -target=vault_kubernetes_auth_backend_role.app
terraform apply -target=vault_ldap_auth_backend_group.admins
terraform apply -target=vault_ldap_auth_backend_group.developers
```

### Phase 4: Integration Setup

```bash
# 1. Configure database secrets engine
terraform apply -target=vault_database_secret_backend_connection.postgresql
terraform apply -target=vault_database_secret_backend_role.readonly
terraform apply -target=vault_database_secret_backend_role.readwrite

# 2. Configure PKI
terraform apply -target=vault_pki_secret_backend_root_cert.this
terraform apply -target=vault_pki_secret_backend_role.server
terraform apply -target=vault_pki_secret_backend_role.client

# 3. Configure transit engine
terraform apply -target=vault_transit_secret_backend_key.this
```

### Phase 5: Monitoring and Security

```bash
# 1. Deploy monitoring stack
terraform apply -target=module.monitoring

# 2. Configure CloudWatch alarms
terraform apply -target=aws_cloudwatch_metric_alarm.vault_high_cpu
terraform apply -target=aws_cloudwatch_metric_alarm.vault_low_memory

# 3. Enable WAF
terraform apply -target=aws_wafv2_web_acl.this
terraform apply -target=aws_wafv2_web_acl_association.this
```

### Phase 6: Testing and Validation

```bash
# 1. Test Vault connectivity
vault status

# 2. Test authentication methods
vault login -method=aws role=admin

# 3. Test secret engines
vault kv put secret/test key=value
vault kv get secret/test

# 4. Test database credentials
vault read database/creds/readonly

# 5. Test PKI
vault write pki_int/issue/example-dot-com common_name="test.example.com"

# 6. Test transit encryption
echo "sensitive data" | vault write transit/encrypt/my-key plaintext=-
```

## Post-Deployment Configuration

### DNS Configuration

```bash
# Create Route 53 record
aws route53 change-resource-record-sets \
  --hosted-zone-id Z123456789 \
  --change-batch '{
    "Changes": [{
      "Action": "CREATE",
      "ResourceRecordSet": {
        "Name": "vault.company.com",
        "Type": "CNAME",
        "TTL": 300,
        "ResourceRecords": [{
          "Value": "'$(terraform output load_balancer_dns_name)'"
        }]
      }
    }]
  }'
```

### Certificate Configuration

```bash
# Validate ACM certificate
aws acm describe-certificate \
  --certificate-arn $(terraform output certificate_arn) \
  --region us-east-1

# Update DNS records for certificate validation
aws acm resend-validation-email \
  --certificate-arn $(terraform output certificate_arn) \
  --domain vault.company.com \
  --validation-domain company.com
```

### Backup Configuration

```bash
# Configure automated backups
aws backup create-backup-plan \
  --backup-plan '{
    "BackupPlanName": "hcp-vault-backup-plan",
    "Rules": [{
      "RuleName": "daily-backup",
      "TargetBackupVaultName": "default",
      "ScheduleExpression": "cron(0 5 ? * * *)",
      "Lifecycle": {
        "DeleteAfterDays": 30
      },
      "CopyActions": [{
        "DestinationBackupVaultArn": "arn:aws:backup:eu-west-1:123456789012:backup-vault:secondary-vault",
        "Lifecycle": {
          "DeleteAfterDays": 365
        }
      }]
    }]
  }'
```

## Usage Examples

### Storing Secrets

```bash
# Store a secret
vault kv put secret/myapp/database \
  username="myuser" \
  password="mypass"

# Retrieve a secret
vault kv get secret/myapp/database
```

### Database Credentials

```bash
# Generate dynamic database credentials
vault read database/creds/readonly
```

### Certificate Management

```bash
# Generate a certificate
vault write pki_int/issue/example-dot-com \
  common_name="app.example.com"
```

### Encryption

```bash
# Encrypt data
vault write transit/encrypt/my-key \
  plaintext=$(echo "sensitive data" | base64)

# Decrypt data
vault write transit/decrypt/my-key \
  ciphertext="vault:v1:..."
```

## Integration Examples

### Kubernetes Integration

#### 1. Service Account Setup

```yaml
apiVersion: v1
kind: ServiceAccount
metadata:
  name: vault-auth
  namespace: production
  annotations:
    eks.amazonaws.com/role-arn: arn:aws:iam::123456789012:role/vault-kubernetes-role

---
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRoleBinding
metadata:
  name: vault-auth-binding
roleRef:
  apiGroup: rbac.authorization.k8s.io
  kind: ClusterRole
  name: system:auth-delegator
subjects:
- kind: ServiceAccount
  name: vault-auth
  namespace: production
```

#### 2. Vault Agent Injector

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: myapp
  namespace: production
  annotations:
    vault.hashicorp.com/agent-inject: "true"
    vault.hashicorp.com/role: "app"
    vault.hashicorp.com/agent-inject-secret-config: "secret/data/myapp/config"
    vault.hashicorp.com/agent-inject-template-config: |
      {{- with secret "secret/data/myapp/config" -}}
      {
        "database_url": "{{ .Data.database_url }}",
        "api_key": "{{ .Data.api_key }}"
      }
      {{- end }}
spec:
  replicas: 3
  selector:
    matchLabels:
      app: myapp
  template:
    metadata:
      labels:
        app: myapp
      annotations:
        vault.hashicorp.com/agent-inject: "true"
        vault.hashicorp.com/role: "app"
    spec:
      serviceAccountName: vault-auth
      containers:
      - name: myapp
        image: myapp:latest
        ports:
        - containerPort: 8080
        env:
        - name: CONFIG_FILE
          value: "/vault/secrets/config.json"
        volumeMounts:
        - name: vault-secrets
          mountPath: /vault/secrets
      volumes:
      - name: vault-secrets
        emptyDir: {}
```

#### 3. CSI Driver Integration

```yaml
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: vault-secrets
  namespace: production
spec:
  accessModes:
    - ReadOnlyMany
  storageClassName: vault-secrets
  resources:
    requests:
      storage: 1Gi

---
apiVersion: secrets-store.csi.x-k8s.io/v1
kind: SecretProviderClass
metadata:
  name: vault-secrets
  namespace: production
spec:
  provider: vault
  parameters:
    vaultAddress: "https://vault.company.com"
    vaultSkipTLSVerify: "false"
    vaultAuthMethod: "kubernetes"
    vaultAuthMountPath: "kubernetes"
    vaultRole: "app"
    objects: |
      - objectName: "db-password"
        secretPath: "database/creds/readonly"
        secretKey: "password"
      - objectName: "api-key"
        secretPath: "secret/data/myapp/api"
        secretKey: "key"
```

### AWS Lambda Integration

#### 1. IAM Role Configuration

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": {
        "Federated": "arn:aws:iam::123456789012:oidc-provider/token.actions.githubusercontent.com"
      },
      "Action": "sts:AssumeRoleWithWebIdentity",
      "Condition": {
        "StringEquals": {
          "token.actions.githubusercontent.com:aud": "sts.amazonaws.com",
          "token.actions.githubusercontent.com:sub": "repo:company/myapp:*"
        }
      }
    }
  ]
}
```

#### 2. Lambda Function with Vault Integration

```python
import os
import json
import boto3
import requests
from typing import Dict, Any

class VaultClient:
    def __init__(self):
        self.vault_addr = os.environ['VAULT_ADDR']
        self.role_arn = os.environ['VAULT_ROLE_ARN']
        self.token = None

    def authenticate(self) -> str:
        """Authenticate with Vault using AWS IAM"""
        sts_client = boto3.client('sts')
        identity = sts_client.get_caller_identity()

        # Get AWS credentials
        credentials = sts_client.get_session_token()

        # Authenticate with Vault
        auth_payload = {
            'role': 'lambda-role',
            'iam_http_request_method': 'POST',
            'iam_request_url': 'https://sts.amazonaws.com/',
            'iam_request_body': f'Action=GetCallerIdentity&Version=2011-06-15',
            'iam_request_headers': json.dumps({
                'Authorization': f'AWS4-HMAC-SHA256 Credential={credentials["Credentials"]["AccessKeyId"]}',
                'Host': 'sts.amazonaws.com',
                'X-Amz-Date': credentials["Credentials"]["AccessKeyId"]  # Simplified
            })
        }

        response = requests.post(
            f"{self.vault_addr}/v1/auth/aws/login",
            json=auth_payload,
            verify=True
        )

        if response.status_code == 200:
            self.token = response.json()['auth']['client_token']
            return self.token
        else:
            raise Exception(f"Vault authentication failed: {response.text}")

    def get_secret(self, path: str) -> Dict[str, Any]:
        """Retrieve secret from Vault"""
        if not self.token:
            self.authenticate()

        headers = {'X-Vault-Token': self.token}
        response = requests.get(
            f"{self.vault_addr}/v1/{path}",
            headers=headers,
            verify=True
        )

        if response.status_code == 200:
            return response.json()['data']
        else:
            raise Exception(f"Failed to get secret: {response.text}")

def lambda_handler(event: Dict[str, Any], context: Any) -> Dict[str, Any]:
    """Main Lambda handler"""
    vault = VaultClient()

    try:
        # Get database credentials
        db_creds = vault.get_secret('database/creds/readonly')

        # Get API configuration
        api_config = vault.get_secret('secret/data/myapp/config')

        # Use credentials
        rds_client = boto3.client('rds',
            aws_access_key_id=db_creds['username'],
            aws_secret_access_key=db_creds['password']
        )

        return {
            'statusCode': 200,
            'body': json.dumps({
                'message': 'Successfully retrieved secrets',
                'config_version': api_config.get('version', 'unknown')
            })
        }

    except Exception as e:
        return {
            'statusCode': 500,
            'body': json.dumps({
                'error': str(e)
            })
        }
```

### CI/CD Pipeline Integration

#### 1. GitHub Actions with OIDC

```yaml
name: Deploy to Production
on:
  push:
    branches: [main]
  workflow_dispatch:

env:
  VAULT_ADDR: 'https://vault.company.com'
  AWS_REGION: 'us-east-1'

permissions:
  id-token: write
  contents: read

jobs:
  deploy:
    runs-on: ubuntu-latest
    steps:
    - name: Checkout code
      uses: actions/checkout@v4

    - name: Configure AWS credentials
      uses: aws-actions/configure-aws-credentials@v4
      with:
        role-to-assume: arn:aws:iam::123456789012:role/github-oidc-role
        aws-region: us-east-1

    - name: Authenticate to Vault
      run: |
        # Get Vault token using AWS auth
        VAULT_TOKEN=$(vault write -field=token auth/aws/login \
          role=github-role \
          header=X-Vault-AWS-IAM-Server-ID=github-actions)

        echo "VAULT_TOKEN=$VAULT_TOKEN" >> $GITHUB_ENV

    - name: Get deployment secrets
      run: |
        # Get database credentials
        vault kv get -format=json secret/data/prod/database > db-secrets.json

        # Get API keys
        vault kv get -format=json secret/data/prod/api > api-secrets.json

        # Export as environment variables
        echo "DB_HOST=$(jq -r '.data.host' db-secrets.json)" >> $GITHUB_ENV
        echo "DB_PASSWORD=$(jq -r '.data.password' db-secrets.json)" >> $GITHUB_ENV
        echo "API_KEY=$(jq -r '.data.key' api-secrets.json)" >> $GITHUB_ENV

    - name: Deploy application
      run: |
        docker build -t myapp:${{ github.sha }} .
        docker run -d \
          -e DB_HOST=$DB_HOST \
          -e DB_PASSWORD=$DB_PASSWORD \
          -e API_KEY=$API_KEY \
          myapp:${{ github.sha }}

    - name: Run database migrations
      run: |
        # Get migration credentials
        MIGRATION_CREDS=$(vault read -format=json database/creds/admin)
        DB_USER=$(echo $MIGRATION_CREDS | jq -r '.data.username')
        DB_PASS=$(echo $MIGRATION_CREDS | jq -r '.data.password')

        # Run migrations
        docker run --rm \
          -e DB_HOST=$DB_HOST \
          -e DB_USER=$DB_USER \
          -e DB_PASS=$DB_PASS \
          migration-tool:latest migrate up
```

#### 2. Jenkins Pipeline

```groovy
pipeline {
    agent any

    environment {
        VAULT_ADDR = 'https://vault.company.com'
        AWS_REGION = 'us-east-1'
    }

    stages {
        stage('Authenticate to Vault') {
            steps {
                script {
                    // Authenticate using AWS IAM
                    def vaultToken = sh(
                        script: '''
                            vault write -field=token auth/aws/login \
                              role=jenkins-role \
                              header=X-Vault-AWS-IAM-Server-ID=jenkins
                        ''',
                        returnStdout: true
                    ).trim()

                    env.VAULT_TOKEN = vaultToken
                }
            }
        }

        stage('Get Secrets') {
            steps {
                script {
                    // Get deployment secrets
                    def dbSecrets = sh(
                        script: 'vault kv get -format=json secret/data/prod/database',
                        returnStdout: true
                    )

                    def apiSecrets = sh(
                        script: 'vault kv get -format=json secret/data/prod/api',
                        returnStdout: true
                    )

                    // Parse JSON and set environment variables
                    def dbData = readJSON text: dbSecrets
                    def apiData = readJSON text: apiSecrets

                    env.DB_HOST = dbData.data.host
                    env.DB_PASSWORD = dbData.data.password
                    env.API_KEY = apiData.data.key
                }
            }
        }

        stage('Deploy') {
            steps {
                sh '''
                    docker build -t myapp:${BUILD_NUMBER} .
                    docker run -d \
                      -e DB_HOST=${DB_HOST} \
                      -e DB_PASSWORD=${DB_PASSWORD} \
                      -e API_KEY=${API_KEY} \
                      myapp:${BUILD_NUMBER}
                '''
            }
        }
    }

    post {
        always {
            // Clean up sensitive data
            sh 'unset VAULT_TOKEN DB_PASSWORD API_KEY'
        }
    }
}
```

#### 3. Azure DevOps Pipeline

```yaml
trigger:
- main

pool:
  vmImage: 'ubuntu-latest'

variables:
  VAULT_ADDR: 'https://vault.company.com'
  AWS_REGION: 'us-east-1'

steps:
- task: AWSShellScript@1
  displayName: 'Authenticate to Vault'
  inputs:
    awsCredentials: 'aws-service-connection'
    regionName: '$(AWS_REGION)'
    scriptType: 'inline'
    inlineScript: |
      # Authenticate with Vault using AWS IAM
      VAULT_TOKEN=$(vault write -field=token auth/aws/login \
        role=azure-devops-role \
        header=X-Vault-AWS-IAM-Server-ID=azure-devops)

      echo "##vso[task.setvariable variable=VAULT_TOKEN;issecret=true]$VAULT_TOKEN"

- task: AWSShellScript@1
  displayName: 'Get Deployment Secrets'
  inputs:
    awsCredentials: 'aws-service-connection'
    regionName: '$(AWS_REGION)'
    scriptType: 'inline'
    inlineScript: |
      # Export Vault token
      export VAULT_TOKEN=$(VAULT_TOKEN)

      # Get database secrets
      vault kv get -format=json secret/data/prod/database > db-secrets.json

      # Get API secrets
      vault kv get -format=json secret/data/prod/api > api-secrets.json

      # Set pipeline variables
      DB_HOST=$(jq -r '.data.host' db-secrets.json)
      DB_PASSWORD=$(jq -r '.data.password' db-secrets.json)
      API_KEY=$(jq -r '.data.key' api-secrets.json)

      echo "##vso[task.setvariable variable=DB_HOST]$DB_HOST"
      echo "##vso[task.setvariable variable=DB_PASSWORD;issecret=true]$DB_PASSWORD"
      echo "##vso[task.setvariable variable=API_KEY;issecret=true]$API_KEY"

- task: Docker@2
  displayName: 'Build and Push Docker Image'
  inputs:
    command: 'buildAndPush'
    repository: 'myapp'
    dockerfile: 'Dockerfile'
    tags: '$(Build.BuildNumber)'

- task: AWSShellScript@1
  displayName: 'Deploy Application'
  inputs:
    awsCredentials: 'aws-service-connection'
    regionName: '$(AWS_REGION)'
    scriptType: 'inline'
    inlineScript: |
      # Deploy using retrieved secrets
      docker run -d \
        -e DB_HOST=$(DB_HOST) \
        -e DB_PASSWORD=$(DB_PASSWORD) \
        -e API_KEY=$(API_KEY) \
        myapp:$(Build.BuildNumber)
```

### Database Integration

#### 1. PostgreSQL Setup

```sql
-- Create Vault admin user
CREATE USER vault_admin WITH ENCRYPTED PASSWORD 'super-secret-password';
GRANT ALL PRIVILEGES ON DATABASE vault TO vault_admin;

-- Create application database
CREATE DATABASE myapp;
GRANT ALL PRIVILEGES ON DATABASE myapp TO vault_admin;

-- Create readonly role
CREATE ROLE readonly;
GRANT CONNECT ON DATABASE myapp TO readonly;
GRANT USAGE ON SCHEMA public TO readonly;
GRANT SELECT ON ALL TABLES IN SCHEMA public TO readonly;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT SELECT ON TABLES TO readonly;
```

#### 2. MySQL Setup

```sql
-- Create Vault admin user
CREATE USER 'vault_admin'@'%' IDENTIFIED BY 'super-secret-password';
GRANT ALL PRIVILEGES ON *.* TO 'vault_admin'@'%' WITH GRANT OPTION;

-- Create application database
CREATE DATABASE myapp;
GRANT ALL PRIVILEGES ON myapp.* TO 'vault_admin'@'%';

-- Create readonly user template
CREATE USER 'readonly'@'%' IDENTIFIED BY 'temp-password';
GRANT SELECT ON myapp.* TO 'readonly'@'%';
FLUSH PRIVILEGES;
```

### Application Integration Patterns

#### 1. Spring Boot Application

```java
@Configuration
public class VaultConfiguration {

    @Value("${vault.uri}")
    private String vaultUri;

    @Value("${vault.token}")
    private String vaultToken;

    @Bean
    public VaultTemplate vaultTemplate() {
        VaultEndpoint endpoint = VaultEndpoint.from(new URI(vaultUri));
        ClientAuthentication authentication = new TokenAuthentication(vaultToken);

        VaultTemplate vaultTemplate = new VaultTemplate(endpoint, authentication);
        vaultTemplate.afterPropertiesSet();

        return vaultTemplate;
    }
}

@Service
public class DatabaseService {

    private final VaultTemplate vaultTemplate;

    public DatabaseService(VaultTemplate vaultTemplate) {
        this.vaultTemplate = vaultTemplate;
    }

    public DatabaseCredentials getCredentials() {
        VaultResponse response = vaultTemplate.read("database/creds/readonly");
        return response.getData().getRequiredData("username", String.class);
    }
}
```

#### 2. Node.js Application

```javascript
const vault = require('node-vault')({
  apiVersion: 'v1',
  endpoint: process.env.VAULT_ADDR,
  token: process.env.VAULT_TOKEN
});

class VaultService {
  async getDatabaseCredentials() {
    try {
      const result = await vault.read('database/creds/readonly');
      return {
        username: result.data.username,
        password: result.data.password,
        host: result.data.host,
        port: result.data.port
      };
    } catch (error) {
      console.error('Failed to get database credentials:', error);
      throw error;
    }
  }

  async getSecret(path) {
    try {
      const result = await vault.read(path);
      return result.data;
    } catch (error) {
      console.error(`Failed to get secret at ${path}:`, error);
      throw error;
    }
  }

  async encryptData(plaintext) {
    try {
      const result = await vault.write('transit/encrypt/my-key', {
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
      const result = await vault.write('transit/decrypt/my-key', {
        ciphertext: ciphertext
      });
      return Buffer.from(result.data.plaintext, 'base64').toString();
    } catch (error) {
      console.error('Failed to decrypt data:', error);
      throw error;
    }
  }
}

module.exports = VaultService;
```

#### 3. Python Application

```python
import os
import hvac
import json
from typing import Dict, Any, Optional

class VaultClient:
    def __init__(self):
        self.client = hvac.Client(
            url=os.getenv('VAULT_ADDR'),
            token=os.getenv('VAULT_TOKEN')
        )

    def get_database_credentials(self, role: str = 'readonly') -> Dict[str, str]:
        """Get dynamic database credentials"""
        try:
            response = self.client.read(f'database/creds/{role}')
            return {
                'username': response['data']['username'],
                'password': response['data']['password'],
                'host': response['data']['host'],
                'port': response['data']['port'],
                'database': response['data']['database']
            }
        except Exception as e:
            raise Exception(f"Failed to get database credentials: {str(e)}")

    def get_secret(self, path: str) -> Dict[str, Any]:
        """Get static secret"""
        try:
            response = self.client.read(path)
            return response['data']
        except Exception as e:
            raise Exception(f"Failed to get secret at {path}: {str(e)}")

    def put_secret(self, path: str, data: Dict[str, Any]) -> bool:
        """Store static secret"""
        try:
            return self.client.write(path, data=data)
        except Exception as e:
            raise Exception(f"Failed to store secret at {path}: {str(e)}")

    def encrypt_data(self, plaintext: str, key: str = 'my-key') -> str:
        """Encrypt data using transit engine"""
        try:
            response = self.client.write(f'transit/encrypt/{key}', plaintext=plaintext)
            return response['data']['ciphertext']
        except Exception as e:
            raise Exception(f"Failed to encrypt data: {str(e)}")

    def decrypt_data(self, ciphertext: str, key: str = 'my-key') -> str:
        """Decrypt data using transit engine"""
        try:
            response = self.client.write(f'transit/decrypt/{key}', ciphertext=ciphertext)
            return response['data']['plaintext']
        except Exception as e:
            raise Exception(f"Failed to decrypt data: {str(e)}")

    def generate_certificate(self, common_name: str, ttl: str = '24h') -> Dict[str, str]:
        """Generate certificate using PKI engine"""
        try:
            response = self.client.write('pki_int/issue/example-dot-com',
                common_name=common_name,
                ttl=ttl
            )
            return {
                'certificate': response['data']['certificate'],
                'private_key': response['data']['private_key'],
                'serial_number': response['data']['serial_number']
            }
        except Exception as e:
            raise Exception(f"Failed to generate certificate: {str(e)}")

# Usage example
if __name__ == '__main__':
    vault = VaultClient()

    # Get database credentials
    db_creds = vault.get_database_credentials()
    print(f"Database user: {db_creds['username']}")

    # Get application secrets
    secrets = vault.get_secret('secret/data/myapp/config')
    print(f"API Key: {secrets['api_key']}")

    # Encrypt sensitive data
    encrypted = vault.encrypt_data('sensitive information')
    print(f"Encrypted: {encrypted}")

    # Decrypt data
    decrypted = vault.decrypt_data(encrypted)
    print(f"Decrypted: {decrypted}")

    # Generate certificate
    cert = vault.generate_certificate('app.example.com')
    print(f"Certificate generated for: {cert['serial_number']}")
```

## Monitoring

### Key Metrics

- **Vault Health**: `/v1/sys/health` endpoint status
- **Request Rate**: API requests per second
- **Error Rate**: Failed requests percentage
- **Token Usage**: Active tokens and leases
- **Secret Engine Usage**: Operations per secret engine

### Alerts

- Vault cluster unhealthy
- High error rates (>5%)
- Certificate expiration (<30 days)
- Storage utilization (>80%)

## Backup and Recovery

### Automated Backups

The implementation includes automated backup procedures:

1. **Snapshot Backups**: Daily snapshots of Vault data
2. **Configuration Backups**: Terraform state and configuration
3. **Key Backups**: KMS key material (if applicable)

### Recovery Procedures

1. **Cluster Recovery**:
   ```bash
   terraform apply -target=hcp_vault_cluster.main
   ```

2. **Data Recovery**:
   ```bash
   vault operator raft snapshot restore backup.snap
   ```

## Security Considerations

### Network Security

- All traffic encrypted with TLS 1.3
- Security groups restrict access to necessary ports
- VPC flow logs enabled for traffic analysis
- WAF protection for public endpoints

### Access Control

- Principle of least privilege
- Role-based access control
- Regular access reviews
- Audit logging for all operations

### Compliance

- PCI-DSS controls implemented
- SOC 2 Type II ready
- Encryption at rest and in transit
- Regular security assessments

## Troubleshooting

### Common Issues

1. **Vault Unreachable**
   - Check ALB health checks
   - Verify security group rules
   - Review CloudWatch logs

2. **Authentication Failures**
   - Verify IAM roles/policies
   - Check Kubernetes service accounts
   - Review LDAP configuration

3. **Secret Engine Issues**
   - Check engine mount status
   - Verify policies and roles
   - Review audit logs

### Logs and Debugging

```bash
# View Vault logs
aws logs tail /aws/vault/prod-vault-logs --follow

# Check Vault status
vault status

# View audit logs
aws s3 ls s3://prod-vault-audit-logs/
```

## Support

For issues and questions:

1. Check the troubleshooting section
2. Review HCP Vault documentation
3. Open an issue in the repository
4. Contact enterprise support

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make changes with tests
4. Submit a pull request

## License

This project is licensed under the MIT License.