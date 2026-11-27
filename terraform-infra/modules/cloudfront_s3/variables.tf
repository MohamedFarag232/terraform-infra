variable "name_prefix" {
  description = "Prefix for all resource names."
  type        = string
}

variable "environment" {
  description = "Deployment environment (development, staging, production)."
  type        = string
}

variable "alb_dns_name" {
  description = "Default DNS name of the ALB."
  type        = string
}

variable "alb_origin_domain" {
  description = "Custom DNS hostname for the ALB origin (must match ACM certificate CN/SAN for HTTPS). Required in production."
  type        = string
  default     = ""
}

variable "origin_verify_secret" {
  description = "Shared secret sent to the ALB in the X-Origin-Verify header."
  type        = string
  sensitive   = true
}

variable "api_gateway_endpoint" {
  description = "API Gateway endpoint URL for notification service. Empty to skip."
  type        = string
  default     = ""
}

variable "acm_certificate_arn" {
  description = "ACM certificate ARN for ALB HTTPS origin. Required in production."
  type        = string
  default     = ""
}

variable "cloudfront_acm_certificate_arn" {
  description = "ACM certificate ARN in us-east-1 for custom CloudFront domain. Empty uses default CloudFront domain."
  type        = string
  default     = ""
}

variable "custom_domain" {
  description = "Custom domain for CloudFront. Requires cloudfront_acm_certificate_arn in us-east-1."
  type        = string
  default     = ""
}

variable "price_class" {
  description = "CloudFront price class."
  type        = string
  default     = "PriceClass_100"
}

variable "force_destroy" {
  description = "Allow destroying the S3 bucket with contents."
  type        = bool
  default     = false
}
