variable "name_prefix" {
  description = "Prefix for all resource names."
  type        = string
}

variable "environment" {
  description = "Deployment environment (development, staging, production)."
  type        = string
}

variable "vpc_id" {
  description = "VPC ID for the target group."
  type        = string
}

variable "public_subnet_ids" {
  description = "Public subnet IDs for the ALB."
  type        = list(string)
}

variable "alb_sg_id" {
  description = "Security Group ID for the ALB."
  type        = string
}

variable "worker_instance_ids" {
  description = "EC2 instance IDs of K3s worker nodes."
  type        = list(string)
}

variable "nodeport" {
  description = "Kubernetes NodePort for the ingress-nginx controller."
  type        = number
  default     = 30080
}

variable "health_check_path" {
  description = "Health check path on the ingress-nginx NodePort (default /healthz)."
  type        = string
  default     = "/healthz"
}

variable "acm_certificate_arn" {
  description = "ACM certificate ARN for HTTPS listener (must match alb_origin_domain). Required in production."
  type        = string
  default     = ""
}

variable "origin_verify_secret" {
  description = "Shared secret sent by CloudFront in X-Origin-Verify header."
  type        = string
  sensitive   = true
}

variable "enable_http_listener" {
  description = "Enable HTTP listener on port 80 (redirects to HTTPS when acm_certificate_arn is set)."
  type        = bool
  default     = true
}

variable "enable_deletion_protection" {
  description = "Enable deletion protection on the ALB."
  type        = bool
  default     = true
}
