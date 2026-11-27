variable "name_prefix" {
  description = "Prefix for resource names."
  type        = string
}

variable "versioning_enabled" {
  description = "Enable S3 versioning for reports and backups."
  type        = bool
  default     = true
}

variable "force_destroy" {
  description = "Allow destroying the bucket with contents."
  type        = bool
  default     = false
}

variable "lifecycle_days" {
  description = "Days after which non-current versions expire."
  type        = number
  default     = 30
}

variable "k3s_role_arn" {
  description = "IAM role ARN for K3s nodes to access the bucket."
  type        = string
  default     = ""
}
