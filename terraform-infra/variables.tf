# ==============================================================================
# Project & Environment
# ==============================================================================

variable "project_name" {
  description = "Name of the project. Used as a prefix for all resource names."
  type        = string
  default     = "apex-inventory"

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{2,28}[a-z0-9]$", var.project_name))
    error_message = "project_name must be 4-30 lowercase alphanumeric characters or hyphens, starting with a letter."
  }
}

variable "environment" {
  description = "Deployment environment (development, staging, production)."
  type        = string
  default     = "production"

  validation {
    condition     = contains(["development", "staging", "production"], var.environment)
    error_message = "environment must be one of: development, staging, production."
  }
}

variable "aws_region" {
  description = "AWS region where all resources will be deployed."
  type        = string
  default     = "us-east-1"
}

# ==============================================================================
# Networking
# ==============================================================================

variable "vpc_cidr" {
  description = "CIDR block for the VPC."
  type        = string
  default     = "10.0.0.0/16"

  validation {
    condition     = can(cidrhost(var.vpc_cidr, 0))
    error_message = "vpc_cidr must be a valid IPv4 CIDR block."
  }
}

variable "az_count" {
  description = "Number of Availability Zones (2 or 3)."
  type        = number
  default     = 3

  validation {
    condition     = var.az_count >= 2 && var.az_count <= 3
    error_message = "az_count must be 2 or 3."
  }
}

variable "nat_strategy" {
  description = "NAT Gateway strategy: 'single' (cost-balanced) or 'per_az' (strict AZ-resilient HA)."
  type        = string
  default     = "per_az"

  validation {
    condition     = contains(["single", "per_az"], var.nat_strategy)
    error_message = "nat_strategy must be 'single' or 'per_az'."
  }
}

variable "enable_vpc_endpoints" {
  description = "Enable VPC interface endpoints for SSM, ECR, CloudWatch Logs, and Secrets Manager."
  type        = bool
  default     = true
}

# ==============================================================================
# Security & Access Control
# ==============================================================================

variable "admin_cidr" {
  description = "Trusted CIDR block for optional Bastion SSH access. Leave empty to use SSM Session Manager only."
  type        = string
  default     = ""

  validation {
    condition     = var.admin_cidr == "" || (can(cidrhost(var.admin_cidr, 0)) && var.admin_cidr != "0.0.0.0/0")
    error_message = "admin_cidr must be empty or a valid CIDR block other than 0.0.0.0/0."
  }
}

variable "ssh_key_name" {
  description = "Optional EC2 Key Pair name. Leave empty to disable SSH key injection (use SSM)."
  type        = string
  default     = ""
}

variable "ecr_repository_arns" {
  description = "Optional list of ECR repository ARNs K3s nodes are allowed to pull from."
  type        = list(string)
  default     = []
}

# ==============================================================================
# K3s Compute
# ==============================================================================

variable "control_plane_count" {
  description = "Number of K3s Control Plane nodes (3 for production HA embedded etcd)."
  type        = number
  default     = 3
}

variable "control_plane_instance_type" {
  description = "EC2 instance type for K3s Control Plane nodes."
  type        = string
  default     = "t3.medium"
}

variable "control_plane_volume_size" {
  description = "Root gp3 EBS volume size (GB) for Control Plane nodes."
  type        = number
  default     = 50
}

variable "worker_count" {
  description = "Number of K3s Worker nodes."
  type        = number
  default     = 2
}

variable "worker_instance_type" {
  description = "EC2 instance type for K3s Worker nodes."
  type        = string
  default     = "t3.large"
}

variable "worker_volume_size" {
  description = "Root gp3 EBS volume size (GB) for Worker nodes."
  type        = number
  default     = 50
}

variable "k3s_nodeport" {
  description = "NodePort exposed by ingress-nginx controller."
  type        = number
  default     = 30080
}

# ==============================================================================
# Bastion
# ==============================================================================

variable "bastion_instance_type" {
  description = "EC2 instance type for the Bastion host."
  type        = string
  default     = "t3.small"
}

variable "bastion_volume_size" {
  description = "Root gp3 EBS volume size (GB) for Bastion."
  type        = number
  default     = 20
}

# ==============================================================================
# ALB & TLS
# ==============================================================================

variable "alb_acm_certificate_arn" {
  description = "ACM certificate ARN for ALB HTTPS listener (must match alb_origin_domain). Required in production."
  type        = string
  default     = ""
}

variable "alb_origin_domain" {
  description = "Custom DNS hostname pointing to the ALB (must match alb_acm_certificate_arn). Required in production."
  type        = string
  default     = ""
}

variable "alb_health_check_path" {
  description = "Health check path for the ALB target group (default /healthz served by ingress-nginx)."
  type        = string
  default     = "/healthz"
}

variable "alb_enable_http_listener" {
  description = "Enable HTTP listener on port 80 (redirects to HTTPS when ACM certificate is configured)."
  type        = bool
  default     = true
}

variable "alb_deletion_protection" {
  description = "Enable deletion protection on the ALB."
  type        = bool
  default     = true
}

# ==============================================================================
# CloudFront & S3 Frontend
# ==============================================================================

variable "cloudfront_custom_domain" {
  description = "Optional custom domain alias for CloudFront."
  type        = string
  default     = ""
}

variable "cloudfront_acm_certificate_arn" {
  description = "ACM certificate ARN in us-east-1 for CloudFront custom domain."
  type        = string
  default     = ""
}

variable "cloudfront_price_class" {
  description = "CloudFront distribution price class."
  type        = string
  default     = "PriceClass_100"
}

# ==============================================================================
# RDS PostgreSQL 16
# ==============================================================================

variable "rds_instance_class" {
  description = "RDS PostgreSQL instance class."
  type        = string
  default     = "db.t4g.medium"
}

variable "rds_allocated_storage" {
  description = "Initial RDS storage in GB."
  type        = number
  default     = 20
}

variable "rds_max_allocated_storage" {
  description = "Maximum RDS autoscaling storage in GB."
  type        = number
  default     = 100
}

variable "rds_multi_az" {
  description = "Enable Multi-AZ for RDS PostgreSQL."
  type        = bool
  default     = true
}

variable "rds_backup_retention_period" {
  description = "RDS automated backup retention days."
  type        = number
  default     = 7
}

variable "rds_deletion_protection" {
  description = "Enable RDS deletion protection."
  type        = bool
  default     = true
}

variable "rds_monitoring_interval" {
  description = "RDS Enhanced Monitoring interval in seconds (0 to disable)."
  type        = number
  default     = 60
}

# ==============================================================================
# Notification Lambda & API Gateway
# ==============================================================================

variable "notification_lambda_runtime" {
  description = "Runtime for Notification Lambda (nodejs20.x or java21)."
  type        = string
  default     = "nodejs20.x"
}

variable "notification_lambda_handler" {
  description = "Handler for Notification Lambda."
  type        = string
  default     = "index.handler"
}

variable "notification_lambda_memory" {
  description = "Memory (MB) for Notification Lambda."
  type        = number
  default     = 512
}

variable "notification_lambda_timeout" {
  description = "Timeout (seconds) for Notification Lambda."
  type        = number
  default     = 30
}

variable "notification_lambda_zip_path" {
  description = "Local path to Notification Lambda ZIP artifact."
  type        = string
  default     = ""
}

variable "notification_lambda_s3_bucket" {
  description = "S3 bucket containing Notification Lambda artifact."
  type        = string
  default     = ""
}

variable "notification_lambda_s3_key" {
  description = "S3 key for Notification Lambda artifact."
  type        = string
  default     = ""
}

variable "jwt_issuer" {
  description = "JWT issuer URL for API Gateway JWT authorizer. Required in production."
  type        = string
  default     = ""
}

variable "jwt_audience" {
  description = "JWT audience for API Gateway JWT authorizer. Required in production."
  type        = string
  default     = ""
}

variable "cors_allowed_origins" {
  description = "Explicit trusted CORS origins for Notification API Gateway (wildcard '*' forbidden in production)."
  type        = list(string)
  default     = []
}

# ==============================================================================
# S3 Reports Bucket
# ==============================================================================

variable "s3_versioning_enabled" {
  description = "Enable versioning on the reports S3 bucket."
  type        = bool
  default     = true
}

variable "s3_force_destroy" {
  description = "Allow destroying S3 buckets with contents."
  type        = bool
  default     = false
}

variable "s3_lifecycle_days" {
  description = "Non-current version expiration days for reports bucket."
  type        = number
  default     = 30
}

# ==============================================================================
# Monitoring & CI/CD
# ==============================================================================

variable "cloudwatch_log_retention_days" {
  description = "CloudWatch log group retention in days."
  type        = number
  default     = 30
}

variable "enable_cloudwatch_alarms" {
  description = "Enable CloudWatch metric alarms and SNS topic."
  type        = bool
  default     = true
}

variable "alarm_notification_emails" {
  description = "Optional email addresses subscribed to CloudWatch alarm SNS notifications."
  type        = list(string)
  default     = []
}

variable "rds_max_connections_threshold" {
  description = "RDS connections alarm threshold."
  type        = number
  default     = 80
}

variable "enable_github_oidc" {
  description = "Enable GitHub Actions OIDC identity provider and roles."
  type        = bool
  default     = true
}

variable "github_repo" {
  description = "GitHub repository (owner/repo) for OIDC trust."
  type        = string
  default     = "your-org/apex-inventory"
}

variable "github_deploy_branch" {
  description = "GitHub branch allowed to assume the deployment role."
  type        = string
  default     = "main"
}

variable "ansible_inventory_path" {
  description = "Path where Terraform writes the generated Ansible inventory."
  type        = string
  default     = "./ansible/inventory/hosts.ini"
}
