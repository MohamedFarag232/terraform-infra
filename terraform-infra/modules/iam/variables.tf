variable "name_prefix" {
  description = "Prefix for all resource names."
  type        = string
}

variable "project_name" {
  description = "Project name used for ECR repository ARN prefix."
  type        = string
}

variable "rds_master_secret_arn" {
  description = "ARN of the RDS master Secrets Manager secret (Bastion admin only)."
  type        = string
}

variable "inventory_db_secret_arn" {
  description = "ARN of the inventory_app Secrets Manager secret."
  type        = string
}

variable "notification_db_secret_arn" {
  description = "ARN of the notification_app Secrets Manager secret."
  type        = string
}

variable "ecr_repository_arns" {
  description = "Optional list of ECR repository ARNs K3s nodes are allowed to pull from."
  type        = list(string)
  default     = []
}

variable "enable_github_oidc" {
  description = "Enable GitHub Actions OIDC provider and roles."
  type        = bool
  default     = true
}

variable "github_repo" {
  description = "GitHub repository in 'owner/repo' format for OIDC trust policy."
  type        = string
  default     = "your-org/apex-inventory"
}

variable "github_deploy_branch" {
  description = "Branch allowed to assume the deployment role."
  type        = string
  default     = "main"
}
