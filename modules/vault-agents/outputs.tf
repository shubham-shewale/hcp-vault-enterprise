output "autoscaling_group_name" {
  description = "Name of the Auto Scaling Group"
  value       = aws_autoscaling_group.vault_agent.name
}

output "autoscaling_group_arn" {
  description = "ARN of the Auto Scaling Group"
  value       = aws_autoscaling_group.vault_agent.arn
}

output "launch_template_id" {
  description = "ID of the launch template"
  value       = aws_launch_template.vault_agent.id
}

output "iam_role_arn" {
  description = "ARN of the IAM role for Vault agents"
  value       = aws_iam_role.vault_agent.arn
}

output "iam_role_name" {
  description = "Name of the IAM role for Vault agents"
  value       = aws_iam_role.vault_agent.name
}

output "target_group_arn" {
  description = "ARN of the target group (if created)"
  value       = length(var.target_group_arns) > 0 ? var.target_group_arns[0] : null
}

output "scale_up_policy_arn" {
  description = "ARN of the scale up policy"
  value       = aws_autoscaling_policy.scale_up.arn
}

output "scale_down_policy_arn" {
  description = "ARN of the scale down policy"
  value       = aws_autoscaling_policy.scale_down.arn
}