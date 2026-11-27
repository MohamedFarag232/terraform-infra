variable "name_prefix" {
  description = "Prefix for all resource names."
  type        = string
}

variable "environment" {
  description = "Deployment environment (development, staging, production)."
  type        = string
}

variable "lambda_runtime" {
  description = "Lambda runtime (e.g., nodejs20.x, java21)."
  type        = string
  default     = "nodejs20.x"
}

variable "lambda_handler" {
  description = "Lambda handler function."
  type        = string
  default     = "index.handler"
}

variable "lambda_memory" {
  description = "Lambda memory in MB."
  type        = number
  default     = 512
}

variable "lambda_timeout" {
  description = "Lambda timeout in seconds."
  type        = number
  default     = 30
}

variable "lambda_zip_path" {
  description = "Local path to Lambda ZIP deployment artifact. Leave empty if using S3."
  type        = string
  default     = ""
}

variable "lambda_s3_bucket" {
  description = "S3 bucket containing the Lambda deployment artifact."
  type        = string
  default     = ""
}

variable "lambda_s3_key" {
  description = "S3 key for the Lambda deployment artifact."
  type        = string
  default     = ""
}

variable "lambda_role_arn" {
  description = "IAM role ARN for the Lambda function."
  type        = string
}

variable "private_app_subnet_ids" {
  description = "Private subnet IDs for Lambda VPC configuration."
  type        = list(string)
}

variable "lambda_sg_id" {
  description = "Security Group ID for the Lambda function."
  type        = string
}

variable "rds_address" {
  description = "RDS hostname."
  type        = string
}

variable "rds_port" {
  description = "RDS port."
  type        = number
  default     = 5432
}

variable "notification_db_secret_arn" {
  description = "ARN of the dedicated notification_app Secrets Manager secret."
  type        = string
}

variable "jwt_issuer" {
  description = "JWT issuer URL for API Gateway authorizer. Required in production."
  type        = string
  default     = ""
}

variable "jwt_audience" {
  description = "JWT audience for API Gateway authorizer. Required in production."
  type        = string
  default     = ""
}

variable "cors_allowed_origins" {
  description = "Explicit trusted CORS allowed origins (no '*' in production)."
  type        = list(string)
  default     = []
}

variable "log_retention_days" {
  description = "CloudWatch log retention in days."
  type        = number
  default     = 30
}

variable "extra_environment_variables" {
  description = "Additional environment variables for the Lambda function."
  type        = map(string)
  default     = {}
}
