variable "name_prefix" {
  description = "Prefix for all resource names."
  type        = string
}

variable "project_name" {
  description = "Project name for log group paths."
  type        = string
}

variable "environment" {
  description = "Environment name for log group paths."
  type        = string
}

variable "log_retention_days" {
  description = "CloudWatch log retention in days."
  type        = number
  default     = 30
}

variable "enable_alarms" {
  description = "Enable CloudWatch metric alarms."
  type        = bool
  default     = true
}

variable "alarm_notification_emails" {
  description = "Optional list of email addresses to subscribe to CloudWatch alarm SNS notifications."
  type        = list(string)
  default     = []
}

variable "control_plane_instance_ids" {
  description = "EC2 instance IDs of control plane nodes."
  type        = list(string)
}

variable "worker_instance_ids" {
  description = "EC2 instance IDs of worker nodes."
  type        = list(string)
}

variable "rds_instance_id" {
  description = "RDS instance identifier for alarms."
  type        = string
}

variable "rds_max_connections_threshold" {
  description = "Max database connections alarm threshold."
  type        = number
  default     = 80
}
