variable "name_prefix" {
  description = "Prefix for all resource names."
  type        = string
}

variable "vpc_id" {
  description = "ID of the VPC."
  type        = string
}

variable "vpc_cidr" {
  description = "CIDR block of the VPC for internal rules."
  type        = string
}

variable "private_app_subnet_cidrs" {
  description = "CIDR blocks of private application subnets for internal NLB health checks."
  type        = list(string)
  default     = []
}

variable "admin_cidr" {
  description = "CIDR block for SSH access to bastion. Empty string disables SSH (SSM-only)."
  type        = string
  default     = ""
}

variable "nodeport" {
  description = "Kubernetes NodePort for the Ingress Controller."
  type        = number
  default     = 30080
}

variable "enable_http_listener" {
  description = "Allow HTTP port 80 from CloudFront on the ALB security group."
  type        = bool
  default     = true
}
