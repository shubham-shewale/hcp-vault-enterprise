#!/bin/bash
set -e

# Install required packages
yum update -y
yum install -y docker jq curl wget unzip

# Start Docker service
systemctl start docker
systemctl enable docker

# Install AWS CLI v2
curl "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o "awscliv2.zip"
unzip awscliv2.zip
sudo ./aws/install

# Install Vault binary
VAULT_VERSION="1.13.0"
wget https://releases.hashicorp.com/vault/${VAULT_VERSION}/vault_${VAULT_VERSION}_linux_amd64.zip
unzip vault_${VAULT_VERSION}_linux_amd64.zip
mv vault /usr/local/bin/
chmod +x /usr/local/bin/vault

# Create Vault configuration
cat > /etc/vault.d/vault.hcl << EOF
listener "tcp" {
  address       = "0.0.0.0:8200"
  tls_cert_file = "/etc/vault.d/tls/vault.crt"
  tls_key_file  = "/etc/vault.d/tls/vault.key"
}

storage "file" {
  path = "/opt/vault/data"
}

api_addr = "https://127.0.0.1:8200"
cluster_addr = "https://127.0.0.1:8201"
ui = true

seal "awskms" {
  region     = "${region}"
  kms_key_id = "${kms_key_id}"
}
EOF

# Create Vault directories
mkdir -p /etc/vault.d/tls
mkdir -p /opt/vault/data

# Generate self-signed certificate for TLS (replace with proper certs in production)
openssl req -new -newkey rsa:4096 -days 365 -nodes -x509 \
  -subj "/C=US/ST=State/L=City/O=Organization/CN=vault.local" \
  -keyout /etc/vault.d/tls/vault.key \
  -out /etc/vault.d/tls/vault.crt

# Set proper permissions
chown -R vault:vault /etc/vault.d /opt/vault
chmod 600 /etc/vault.d/tls/vault.key

# Create Vault service
cat > /etc/systemd/system/vault.service << EOF
[Unit]
Description=HashiCorp Vault
Documentation=https://www.vaultproject.io/
Requires=network-online.target
After=network-online.target

[Service]
User=vault
Group=vault
ExecStart=/usr/local/bin/vault server -config=/etc/vault.d/vault.hcl
ExecReload=/bin/kill -HUP \$MAINPID
KillMode=process
KillSignal=SIGTERM
Restart=on-failure
LimitNOFILE=65536

[Install]
WantedBy=multi-user.target
EOF

# Create vault user
useradd --system --home /etc/vault.d --shell /bin/false vault

# Enable and start Vault service
systemctl enable vault
systemctl start vault

# Wait for Vault to start
sleep 10

# Initialize Vault if not already initialized
if ! vault status > /dev/null 2>&1; then
  echo "Initializing Vault..."
  vault operator init -key-shares=5 -key-threshold=3 > /root/vault-init.txt
  chmod 600 /root/vault-init.txt
fi

# Configure Vault agent
cat > /etc/vault.d/agent.hcl << EOF
exit_after_auth = false
pid_file = "/var/run/vault-agent.pid"

auto_auth {
  method "aws" {
    mount_path = "auth/aws"
    config = {
      type = "iam"
      role = "${cluster_id}-vault-agent-role"
    }
  }

  sink "file" {
    config = {
      path = "/etc/vault.d/token"
    }
  }
}

cache {
  use_auto_auth_token = true
}

listener "tcp" {
  address = "127.0.0.1:8100"
  tls_disable = true
}

vault {
  address = "${vault_public_endpoint}"
  tls_skip_verify = false
}
EOF

# Create Vault agent service
cat > /etc/systemd/system/vault-agent.service << EOF
[Unit]
Description=HashiCorp Vault Agent
Requires=network-online.target vault.service
After=network-online.target vault.service

[Service]
User=vault
Group=vault
ExecStart=/usr/local/bin/vault agent -config=/etc/vault.d/agent.hcl
Restart=on-failure
LimitNOFILE=65536

[Install]
WantedBy=multi-user.target
EOF

# Enable and start Vault agent
systemctl enable vault-agent
systemctl start vault-agent

# Install CloudWatch agent for monitoring
wget https://s3.amazonaws.com/amazoncloudwatch-agent/amazon_linux/amd64/latest/amazon-cloudwatch-agent.rpm
rpm -U amazon-cloudwatch-agent.rpm

# Configure CloudWatch agent
cat > /opt/aws/amazon-cloudwatch-agent/etc/amazon-cloudwatch-agent.json << EOF
{
  "logs": {
    "logs_collected": {
      "files": {
        "collect_list": [
          {
            "file_path": "/opt/vault/logs/vault.log",
            "log_group_name": "${cluster_id}-vault-logs",
            "log_stream_name": "{instance_id}"
          }
        ]
      }
    }
  },
  "metrics": {
    "metrics_collected": {
      "cpu": {
        "measurement": [
          "cpu_usage_idle",
          "cpu_usage_iowait",
          "cpu_usage_user",
          "cpu_usage_system"
        ],
        "metrics_collection_interval": 60
      },
      "disk": {
        "measurement": [
          "disk_used_percent"
        ],
        "resources": [
          "*"
        ],
        "metrics_collection_interval": 60
      },
      "mem": {
        "measurement": [
          "mem_used_percent"
        ],
        "metrics_collection_interval": 60
      }
    }
  }
}
EOF

# Start CloudWatch agent
/opt/aws/amazon-cloudwatch-agent/bin/amazon-cloudwatch-agent-ctl -a fetch-config -m ec2 -c file:/opt/aws/amazon-cloudwatch-agent/etc/amazon-cloudwatch-agent.json -s

echo "Vault agent setup complete"