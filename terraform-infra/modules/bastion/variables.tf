variable "name_prefix" {
  description = "Prefix for all resource names."
  type        = string
}

variable "public_subnet_id" {
  description = "Public subnet ID for the bastion host."
  type        = string
}

variable "bastion_sg_id" {
  description = "Security Group ID for the bastion host."
  type        = string
}

variable "instance_profile_name" {
  description = "IAM instance profile name for the bastion."
  type        = string
}

variable "instance_type" {
  description = "EC2 instance type for the bastion."
  type        = string
  default     = "t3.small"
}

variable "volume_size" {
  description = "Root EBS volume size (GB)."
  type        = number
  default     = 20
}

variable "ssh_key_name" {
  description = "EC2 key pair name. Leave empty for SSM-only access."
  type        = string
  default     = ""
}
