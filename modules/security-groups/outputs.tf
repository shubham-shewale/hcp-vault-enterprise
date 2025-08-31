output "vault_agents_sg_id" {
  description = "Security group ID for Vault agents"
  value       = aws_security_group.vault_agents.id
}

output "alb_sg_id" {
  description = "Security group ID for Application Load Balancer"
  value       = aws_security_group.alb.id
}

output "database_sg_id" {
  description = "Security group ID for database"
  value       = var.create_database_sg ? aws_security_group.database[0].id : null
}

output "monitoring_sg_id" {
  description = "Security group ID for monitoring"
  value       = var.create_monitoring_sg ? aws_security_group.monitoring[0].id : null
}

output "vault_agents_sg_arn" {
  description = "Security group ARN for Vault agents"
  value       = aws_security_group.vault_agents.arn
}

output "alb_sg_arn" {
  description = "Security group ARN for Application Load Balancer"
  value       = aws_security_group.alb.arn
}