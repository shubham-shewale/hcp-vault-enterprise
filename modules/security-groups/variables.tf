variable "name_prefix" {
  description = "Prefix for security group names"
  type        = string
  default     = ""
}

variable "vpc_id" {
  description = "VPC ID"
  type        = string
}

variable "allowed_ssh_cidr_blocks" {
  description = "CIDR blocks allowed for SSH access"
  type        = list(string)
  default     = ["10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16"]
}

variable "allowed_monitoring_cidr_blocks" {
  description = "CIDR blocks allowed for monitoring access"
  type        = list(string)
  default     = ["10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16"]
}

variable "create_database_sg" {
  description = "Create database security group"
  type        = bool
  default     = false
}

variable "database_port" {
  description = "Database port"
  type        = number
  default     = 5432
}

variable "create_monitoring_sg" {
  description = "Create monitoring security group"
  type        = bool
  default     = false
}

variable "tags" {
  description = "Tags to apply to resources"
  type        = map(string)
  default     = {}
}