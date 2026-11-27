variable "name_prefix" {
  description = "Prefix for all resource names."
  type        = string
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC."
  type        = string
  default     = "10.0.0.0/16"

  validation {
    condition     = can(cidrhost(var.vpc_cidr, 0))
    error_message = "vpc_cidr must be a valid CIDR block."
  }
}

variable "az_count" {
  description = "Number of Availability Zones to use (max 3)."
  type        = number
  default     = 3

  validation {
    condition     = var.az_count >= 2 && var.az_count <= 3
    error_message = "az_count must be 2 or 3."
  }
}

variable "nat_strategy" {
  description = "NAT Gateway strategy: 'single' (cost-saving, shared NAT) or 'per_az' (HA, one NAT per AZ)."
  type        = string
  default     = "single"

  validation {
    condition     = contains(["single", "per_az"], var.nat_strategy)
    error_message = "nat_strategy must be 'single' or 'per_az'."
  }
}

variable "aws_region" {
  description = "AWS region for endpoint service names."
  type        = string
}

variable "enable_vpc_endpoints" {
  description = "Enable VPC interface endpoints for SSM, ECR, CloudWatch, and Secrets Manager. These have per-hour costs."
  type        = bool
  default     = true
}
