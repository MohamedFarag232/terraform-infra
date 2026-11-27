output "ec2_syslog_log_group" {
  description = "CloudWatch log group for EC2 syslog."
  value       = aws_cloudwatch_log_group.ec2_syslog.name
}

output "ec2_auth_log_group" {
  description = "CloudWatch log group for EC2 auth."
  value       = aws_cloudwatch_log_group.ec2_auth.name
}

output "kubernetes_log_group" {
  description = "CloudWatch log group for Kubernetes."
  value       = aws_cloudwatch_log_group.kubernetes.name
}

output "k3s_service_log_group" {
  description = "CloudWatch log group for K3s service."
  value       = aws_cloudwatch_log_group.k3s_service.name
}

output "cloudwatch_agent_ssm_parameter" {
  description = "SSM parameter name for CloudWatch Agent config."
  value       = aws_ssm_parameter.cloudwatch_agent_config.name
}

output "sns_topic_arn" {
  description = "SNS topic ARN for CloudWatch alarm notifications."
  value       = var.enable_alarms ? aws_sns_topic.alarms[0].arn : ""
}
