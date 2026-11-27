variable "name_prefix" {
  description = "Prefix for all resource names."
  type        = string
}

variable "private_db_subnet_ids" {
  description = "List of private database subnet IDs."
  type        = list(string)
}

variable "rds_sg_id" {
  description = "Security Group ID for the RDS instance."
  type        = string
}

variable "instance_class" {
  description = "RDS instance class."
  type        = string
  default     = "db.t4g.medium"
}

variable "allocated_storage" {
  description = "Initial storage allocation in GB."
  type        = number
  default     = 20
}

variable "max_allocated_storage" {
  description = "Maximum storage autoscaling limit in GB."
  type        = number
  default     = 100
}

variable "database_name" {
  description = "Default database name created by RDS (inventory_db). notification_db is created via post-provision init script."
  type        = string
  default     = "inventory_db"
}

variable "master_username" {
  description = "Master username for the RDS instance."
  type        = string
  default     = "dbadmin"
}

variable "multi_az" {
  description = "Enable Multi-AZ deployment for high availability."
  type        = bool
  default     = true
}

variable "backup_retention_period" {
  description = "Number of days to retain automated backups."
  type        = number
  default     = 7
}

variable "deletion_protection" {
  description = "Enable deletion protection."
  type        = bool
  default     = true
}

variable "monitoring_interval" {
  description = "Enhanced monitoring interval in seconds (0 to disable, or 1, 5, 10, 15, 30, 60)."
  type        = number
  default     = 60

  validation {
    condition     = contains([0, 1, 5, 10, 15, 30, 60], var.monitoring_interval)
    error_message = "monitoring_interval must be 0, 1, 5, 10, 15, 30, or 60."
  }
}

variable "performance_insights_enabled" {
  description = "Enable Performance Insights."
  type        = bool
  default     = true
}

variable "secret_recovery_window_days" {
  description = "Number of days Secrets Manager retains a deleted secret."
  type        = number
  default     = 7
}
