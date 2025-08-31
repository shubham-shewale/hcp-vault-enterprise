# Security group for Vault agents
resource "aws_security_group" "vault_agents" {
  name_prefix = "${var.name_prefix}-vault-agents-"
  description = "Security group for Vault agent instances"
  vpc_id      = var.vpc_id

  # Inbound rules
  ingress {
    description = "Vault API access from ALB"
    from_port   = 8200
    to_port     = 8200
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]  # Will be restricted to ALB security group
  }

  ingress {
    description = "SSH access for management"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = var.allowed_ssh_cidr_blocks
  }

  # Outbound rules
  egress {
    description = "Allow all outbound traffic"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(
    {
      Name = "${var.name_prefix}-vault-agents"
    },
    var.tags
  )
}

# Security group for Application Load Balancer
resource "aws_security_group" "alb" {
  name_prefix = "${var.name_prefix}-alb-"
  description = "Security group for Application Load Balancer"
  vpc_id      = var.vpc_id

  # Inbound rules
  ingress {
    description = "HTTPS access from anywhere"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "HTTP access from anywhere (redirect to HTTPS)"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # Outbound rules - Least privilege access
  egress {
    description = "Allow HTTPS outbound to HCP Vault and AWS services"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description = "Allow DNS resolution"
    from_port   = 53
    to_port     = 53
    protocol    = "udp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description = "Allow NTP for time synchronization"
    from_port   = 123
    to_port     = 123
    protocol    = "udp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(
    {
      Name = "${var.name_prefix}-alb"
    },
    var.tags
  )
}

# Update Vault agents security group to allow traffic from ALB
resource "aws_security_group_rule" "vault_agents_from_alb" {
  type                     = "ingress"
  from_port                = 8200
  to_port                  = 8200
  protocol                 = "tcp"
  security_group_id        = aws_security_group.vault_agents.id
  source_security_group_id = aws_security_group.alb.id
  description              = "Allow Vault API access from ALB"
}

# Security group for database access (if needed)
resource "aws_security_group" "database" {
  count = var.create_database_sg ? 1 : 0

  name_prefix = "${var.name_prefix}-database-"
  description = "Security group for database instances"
  vpc_id      = var.vpc_id

  # Inbound rules
  ingress {
    description = "Database access from Vault agents"
    from_port   = var.database_port
    to_port     = var.database_port
    protocol    = "tcp"
    security_groups = [aws_security_group.vault_agents.id]
  }

  # Outbound rules - Least privilege access
  egress {
    description = "Allow HTTPS outbound for health checks and monitoring"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description = "Allow DNS resolution"
    from_port   = 53
    to_port     = 53
    protocol    = "udp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(
    {
      Name = "${var.name_prefix}-database"
    },
    var.tags
  )
}

# Security group for monitoring instances
resource "aws_security_group" "monitoring" {
  count = var.create_monitoring_sg ? 1 : 0

  name_prefix = "${var.name_prefix}-monitoring-"
  description = "Security group for monitoring instances"
  vpc_id      = var.vpc_id

  # Inbound rules
  ingress {
    description = "SSH access for management"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = var.allowed_ssh_cidr_blocks
  }

  ingress {
    description = "Grafana access"
    from_port   = 3000
    to_port     = 3000
    protocol    = "tcp"
    cidr_blocks = var.allowed_monitoring_cidr_blocks
  }

  # Outbound rules
  egress {
    description = "Allow all outbound traffic"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(
    {
      Name = "${var.name_prefix}-monitoring"
    },
    var.tags
  )
}