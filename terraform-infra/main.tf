# ==============================================================================
# Apex Inventory - Production AWS Infrastructure
# ==============================================================================

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = local.common_tags
  }
}

data "aws_caller_identity" "current" {}

# Shared secret for CloudFront -> ALB X-Origin-Verify authentication
resource "random_password" "origin_verify" {
  length  = 40
  special = false
}

# ==============================================================================
# 1. Networking (VPC, 3-tier Subnets across 3 AZs, NAT, VPC Endpoints)
# ==============================================================================

module "networking" {
  source = "./modules/networking"

  name_prefix          = local.name_prefix
  vpc_cidr             = var.vpc_cidr
  az_count             = var.az_count
  nat_strategy         = var.nat_strategy
  aws_region           = var.aws_region
  enable_vpc_endpoints = var.enable_vpc_endpoints
}

# ==============================================================================
# 2. Security Groups
# ==============================================================================

module "security" {
  source = "./modules/security"

  name_prefix              = local.name_prefix
  vpc_id                   = module.networking.vpc_id
  vpc_cidr                 = module.networking.vpc_cidr
  private_app_subnet_cidrs = module.networking.private_app_subnet_cidrs
  admin_cidr               = var.admin_cidr
  nodeport                 = var.k3s_nodeport
  enable_http_listener     = var.alb_enable_http_listener
}

# ==============================================================================
# 3. RDS PostgreSQL 16 (Multi-AZ, Private DB Subnets, Secrets Manager)
# ==============================================================================

module "rds" {
  source = "./modules/rds"

  name_prefix             = local.name_prefix
  private_db_subnet_ids   = module.networking.private_db_subnet_ids
  rds_sg_id               = module.security.rds_sg_id
  instance_class          = var.rds_instance_class
  allocated_storage       = var.rds_allocated_storage
  max_allocated_storage   = var.rds_max_allocated_storage
  multi_az                = var.rds_multi_az
  backup_retention_period = var.rds_backup_retention_period
  deletion_protection     = var.rds_deletion_protection
  monitoring_interval     = var.rds_monitoring_interval
}

# ==============================================================================
# 4. IAM Roles & GitHub Actions OIDC
# ==============================================================================

module "iam" {
  source = "./modules/iam"

  name_prefix                = local.name_prefix
  project_name               = var.project_name
  rds_master_secret_arn      = module.rds.rds_secret_arn
  inventory_db_secret_arn    = module.rds.inventory_db_secret_arn
  notification_db_secret_arn = module.rds.notification_db_secret_arn
  ecr_repository_arns        = var.ecr_repository_arns
  enable_github_oidc         = var.enable_github_oidc
  github_repo                = var.github_repo
  github_deploy_branch       = var.github_deploy_branch
}

# ==============================================================================
# 5. S3 Reports & Backups Bucket
# ==============================================================================

module "s3" {
  source = "./modules/s3"

  name_prefix        = local.name_prefix
  versioning_enabled = var.s3_versioning_enabled
  force_destroy      = var.s3_force_destroy
  lifecycle_days     = var.s3_lifecycle_days
  k3s_role_arn       = module.iam.k3s_role_arn
}

# ==============================================================================
# 6. Bastion Host (Public Subnet + SSM Session Manager)
# ==============================================================================

module "bastion" {
  source = "./modules/bastion"

  name_prefix           = local.name_prefix
  public_subnet_id      = module.networking.public_subnet_ids[0]
  bastion_sg_id         = module.security.bastion_sg_id
  instance_profile_name = module.iam.bastion_instance_profile_name
  instance_type         = var.bastion_instance_type
  volume_size           = var.bastion_volume_size
  ssh_key_name          = var.ssh_key_name
}

# ==============================================================================
# 7. Compute (K3s Control Plane, Internal API NLB, & Workers)
# ==============================================================================

module "compute" {
  source = "./modules/compute"

  name_prefix                 = local.name_prefix
  vpc_id                      = module.networking.vpc_id
  private_app_subnet_ids      = module.networking.private_app_subnet_ids
  control_plane_sg_id         = module.security.control_plane_sg_id
  worker_sg_id                = module.security.worker_sg_id
  instance_profile_name       = module.iam.k3s_instance_profile_name
  ssh_key_name                = var.ssh_key_name
  control_plane_count         = var.control_plane_count
  control_plane_instance_type = var.control_plane_instance_type
  control_plane_volume_size   = var.control_plane_volume_size
  worker_count                = var.worker_count
  worker_instance_type        = var.worker_instance_type
  worker_volume_size          = var.worker_volume_size
}

# ==============================================================================
# 8. Application Load Balancer (CloudFront-Verified -> K3s Workers NodePort)
# ==============================================================================

module "alb" {
  source = "./modules/alb"

  name_prefix                = local.name_prefix
  environment                = var.environment
  vpc_id                     = module.networking.vpc_id
  public_subnet_ids          = module.networking.public_subnet_ids
  alb_sg_id                  = module.security.alb_sg_id
  worker_instance_ids        = module.compute.worker_instance_ids
  nodeport                   = var.k3s_nodeport
  health_check_path          = var.alb_health_check_path
  acm_certificate_arn        = var.alb_acm_certificate_arn
  origin_verify_secret       = random_password.origin_verify.result
  enable_http_listener       = var.alb_enable_http_listener
  enable_deletion_protection = var.alb_deletion_protection
}

# ==============================================================================
# 9. Notification Service (Lambda + API Gateway HTTP API v2)
# ==============================================================================

module "lambda_apigw" {
  source = "./modules/lambda_apigw"

  name_prefix                = local.name_prefix
  environment                = var.environment
  lambda_runtime             = var.notification_lambda_runtime
  lambda_handler             = var.notification_lambda_handler
  lambda_memory              = var.notification_lambda_memory
  lambda_timeout             = var.notification_lambda_timeout
  lambda_zip_path            = var.notification_lambda_zip_path
  lambda_s3_bucket           = var.notification_lambda_s3_bucket
  lambda_s3_key              = var.notification_lambda_s3_key
  lambda_role_arn            = module.iam.lambda_role_arn
  private_app_subnet_ids     = module.networking.private_app_subnet_ids
  lambda_sg_id               = module.security.lambda_sg_id
  rds_address                = module.rds.rds_address
  rds_port                   = module.rds.rds_port
  notification_db_secret_arn = module.rds.notification_db_secret_arn
  jwt_issuer                 = var.jwt_issuer
  jwt_audience               = var.jwt_audience
  cors_allowed_origins       = var.cors_allowed_origins
  log_retention_days         = var.cloudwatch_log_retention_days
}

# ==============================================================================
# 10. Frontend Edge (CloudFront + Private S3 SPA Bucket)
# ==============================================================================

module "cloudfront_s3" {
  source = "./modules/cloudfront_s3"

  name_prefix                    = local.name_prefix
  environment                    = var.environment
  alb_dns_name                   = module.alb.alb_dns_name
  alb_origin_domain              = var.alb_origin_domain
  origin_verify_secret           = random_password.origin_verify.result
  api_gateway_endpoint           = module.lambda_apigw.api_gateway_endpoint
  acm_certificate_arn            = var.alb_acm_certificate_arn
  cloudfront_acm_certificate_arn = var.cloudfront_acm_certificate_arn
  custom_domain                  = var.cloudfront_custom_domain
  price_class                    = var.cloudfront_price_class
  force_destroy                  = var.s3_force_destroy
}

# ==============================================================================
# 11. Scoped GitHub Actions Deploy Policy (No Dependency Cycle)
# ==============================================================================

resource "aws_iam_role_policy" "github_deploy_scoped" {
  count = var.enable_github_oidc ? 1 : 0

  name = "${local.name_prefix}-github-deploy-scoped"
  role = module.iam.github_deploy_role_id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "S3FrontendBucketOnly"
        Effect = "Allow"
        Action = ["s3:PutObject", "s3:GetObject", "s3:DeleteObject", "s3:ListBucket"]
        Resource = [
          module.cloudfront_s3.s3_frontend_bucket_arn,
          "${module.cloudfront_s3.s3_frontend_bucket_arn}/*"
        ]
      },
      {
        Sid      = "CloudFrontDistributionOnly"
        Effect   = "Allow"
        Action   = ["cloudfront:CreateInvalidation", "cloudfront:GetInvalidation"]
        Resource = [module.cloudfront_s3.cloudfront_distribution_arn]
      },
      {
        Sid    = "SSMSendCommandToK3sControlPlane"
        Effect = "Allow"
        Action = ["ssm:SendCommand"]
        Resource = concat(
          module.compute.control_plane_instance_arns,
          ["arn:aws:ssm:${var.aws_region}::document/AWS-RunShellScript"]
        )
      },
      {
        Sid      = "SSMGetCommandInvocation"
        Effect   = "Allow"
        Action   = ["ssm:GetCommandInvocation"]
        Resource = ["arn:aws:ssm:${var.aws_region}:${data.aws_caller_identity.current.account_id}:*"]
      }
    ]
  })
}

# ==============================================================================
# 12. Monitoring (CloudWatch Log Groups, SSM Agent Config, SNS, Metric Alarms)
# ==============================================================================

module "monitoring" {
  source = "./modules/monitoring"

  name_prefix                   = local.name_prefix
  project_name                  = var.project_name
  environment                   = var.environment
  log_retention_days            = var.cloudwatch_log_retention_days
  enable_alarms                 = var.enable_cloudwatch_alarms
  alarm_notification_emails     = var.alarm_notification_emails
  control_plane_instance_ids    = module.compute.control_plane_instance_ids
  worker_instance_ids           = module.compute.worker_instance_ids
  rds_instance_id               = module.rds.rds_instance_id
  rds_max_connections_threshold = var.rds_max_connections_threshold
}

# ==============================================================================
# 13. Ansible Inventory Generation (SSM Connection + Internal NLB Endpoint)
# ==============================================================================

resource "local_file" "ansible_inventory" {
  content = templatefile("${path.module}/templates/inventory.tftpl", {
    bastion_instance_id    = module.bastion.bastion_instance_id
    bastion_public_ip      = module.bastion.bastion_public_ip
    cp_instance_ids        = module.compute.control_plane_instance_ids
    cp_private_ips         = module.compute.control_plane_private_ips
    worker_instance_ids    = module.compute.worker_instance_ids
    worker_private_ips     = module.compute.worker_private_ips
    k3s_api_endpoint       = module.compute.k3s_api_nlb_dns_name
    ssh_user               = local.ssh_user
    project_name           = var.project_name
    environment            = var.environment
    aws_region             = var.aws_region
    cw_agent_ssm_parameter = module.monitoring.cloudwatch_agent_ssm_parameter
    kubernetes_log_group   = module.monitoring.kubernetes_log_group
    k3s_nodeport           = var.k3s_nodeport
  })
  filename        = var.ansible_inventory_path
  file_permission = "0640"
}
