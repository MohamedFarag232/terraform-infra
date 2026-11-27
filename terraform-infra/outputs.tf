# ==============================================================================
# Networking Outputs
# ==============================================================================

output "vpc_id" {
  description = "ID of the VPC."
  value       = module.networking.vpc_id
}

output "public_subnet_ids" {
  description = "IDs of the public subnets."
  value       = module.networking.public_subnet_ids
}

output "private_app_subnet_ids" {
  description = "IDs of the private application subnets."
  value       = module.networking.private_app_subnet_ids
}

output "private_db_subnet_ids" {
  description = "IDs of the private database subnets."
  value       = module.networking.private_db_subnet_ids
}

# ==============================================================================
# Compute & K3s Internal API NLB Outputs
# ==============================================================================

output "control_plane_instance_ids" {
  description = "EC2 instance IDs of K3s Control Plane nodes."
  value       = module.compute.control_plane_instance_ids
}

output "worker_instance_ids" {
  description = "EC2 instance IDs of K3s Worker nodes."
  value       = module.compute.worker_instance_ids
}

output "k3s_api_nlb_dns_name" {
  description = "Internal NLB DNS name for the K3s Kubernetes API (port 6443)."
  value       = module.compute.k3s_api_nlb_dns_name
}

output "k3s_api_nlb_arn" {
  description = "ARN of the internal K3s Kubernetes API NLB."
  value       = module.compute.k3s_api_nlb_arn
}

# ==============================================================================
# ALB Outputs
# ==============================================================================

output "alb_dns_name" {
  description = "DNS name of the Application Load Balancer."
  value       = module.alb.alb_dns_name
}

output "alb_arn" {
  description = "ARN of the Application Load Balancer."
  value       = module.alb.alb_arn
}

# ==============================================================================
# Frontend Outputs
# ==============================================================================

output "cloudfront_distribution_domain" {
  description = "Domain name of the CloudFront distribution."
  value       = module.cloudfront_s3.cloudfront_distribution_domain
}

output "cloudfront_distribution_id" {
  description = "ID of the CloudFront distribution."
  value       = module.cloudfront_s3.cloudfront_distribution_id
}

output "s3_frontend_bucket_name" {
  description = "Name of the private S3 frontend bucket."
  value       = module.cloudfront_s3.s3_frontend_bucket_name
}

# ==============================================================================
# Database & Secrets Outputs
# ==============================================================================

output "rds_endpoint" {
  description = "RDS PostgreSQL endpoint (hostname:port)."
  value       = module.rds.rds_endpoint
}

output "rds_port" {
  description = "RDS PostgreSQL port."
  value       = module.rds.rds_port
}

output "rds_secret_arn" {
  description = "ARN of the Secrets Manager secret containing RDS master credentials (admin only)."
  value       = module.rds.rds_secret_arn
}

output "inventory_db_secret_arn" {
  description = "ARN of the Secrets Manager secret for inventory_app."
  value       = module.rds.inventory_db_secret_arn
}

output "notification_db_secret_arn" {
  description = "ARN of the Secrets Manager secret for notification_app."
  value       = module.rds.notification_db_secret_arn
}

# ==============================================================================
# Notification Service Outputs
# ==============================================================================

output "api_gateway_endpoint" {
  description = "API Gateway HTTP API v2 endpoint URL."
  value       = module.lambda_apigw.api_gateway_endpoint
}

output "notification_lambda_function_name" {
  description = "Name of the Notification Lambda function."
  value       = module.lambda_apigw.lambda_function_name
}

# ==============================================================================
# Administration Outputs
# ==============================================================================

output "bastion_instance_id" {
  description = "EC2 instance ID of the Bastion host (use with AWS SSM Session Manager)."
  value       = module.bastion.bastion_instance_id
}

output "bastion_public_ip" {
  description = "Public IP address of the Bastion host."
  value       = module.bastion.bastion_public_ip
}

# ==============================================================================
# Monitoring, Storage & CI/CD Outputs
# ==============================================================================

output "cloudwatch_log_groups" {
  description = "CloudWatch log group names for EC2, Kubernetes, Lambda, and API Gateway."
  value = {
    ec2_syslog  = module.monitoring.ec2_syslog_log_group
    ec2_auth    = module.monitoring.ec2_auth_log_group
    kubernetes  = module.monitoring.kubernetes_log_group
    k3s_service = module.monitoring.k3s_service_log_group
    lambda      = module.lambda_apigw.lambda_log_group_name
    apigw       = module.lambda_apigw.apigw_log_group_name
  }
}

output "alarm_sns_topic_arn" {
  description = "SNS topic ARN for CloudWatch alarm notifications."
  value       = module.monitoring.sns_topic_arn
}

output "s3_reports_bucket_name" {
  description = "Name of the S3 reports and backups bucket."
  value       = module.s3.bucket_name
}

output "github_plan_role_arn" {
  description = "IAM Role ARN for GitHub Actions Terraform Plan (read-only)."
  value       = module.iam.github_plan_role_arn
}

output "github_deploy_role_arn" {
  description = "IAM Role ARN for GitHub Actions application deployment."
  value       = module.iam.github_deploy_role_arn
}
