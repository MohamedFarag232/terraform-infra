output "rds_endpoint" {
  description = "RDS endpoint (hostname:port)."
  value       = aws_db_instance.main.endpoint
}

output "rds_address" {
  description = "RDS hostname."
  value       = aws_db_instance.main.address
}

output "rds_port" {
  description = "RDS port number."
  value       = aws_db_instance.main.port
}

output "rds_instance_id" {
  description = "RDS instance identifier."
  value       = aws_db_instance.main.identifier
}

output "rds_secret_arn" {
  description = "ARN of the Secrets Manager secret for RDS master credentials (admin only)."
  value       = aws_secretsmanager_secret.rds.arn
}

output "rds_secret_name" {
  description = "Name of the RDS master Secrets Manager secret."
  value       = aws_secretsmanager_secret.rds.name
}

output "inventory_db_secret_arn" {
  description = "ARN of the Secrets Manager secret for inventory_app."
  value       = aws_secretsmanager_secret.inventory_app.arn
}

output "notification_db_secret_arn" {
  description = "ARN of the Secrets Manager secret for notification_app."
  value       = aws_secretsmanager_secret.notification_app.arn
}

output "database_name" {
  description = "Name of the default database."
  value       = aws_db_instance.main.db_name
}
