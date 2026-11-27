variable "name_prefix" {
  description = "Prefix for all resource names."
  type        = string
}

variable "vpc_id" {
  description = "VPC ID for the K3s internal API NLB target group."
  type        = string
}

variable "private_app_subnet_ids" {
  description = "List of private application subnet IDs for K3s nodes and internal NLB."
  type        = list(string)
}

variable "control_plane_sg_id" {
  description = "Security Group ID for control plane nodes."
  type        = string
}

variable "worker_sg_id" {
  description = "Security Group ID for worker nodes."
  type        = string
}

variable "instance_profile_name" {
  description = "IAM instance profile name for K3s nodes."
  type        = string
}

variable "ssh_key_name" {
  description = "EC2 key pair name. Leave empty to disable SSH key."
  type        = string
  default     = ""
}

variable "control_plane_count" {
  description = "Number of control plane nodes. Use 3 for HA with embedded etcd."
  type        = number
  default     = 3

  validation {
    condition     = contains([1, 3], var.control_plane_count)
    error_message = "control_plane_count must be 1 (dev) or 3 (HA production)."
  }
}

variable "control_plane_instance_type" {
  description = "EC2 instance type for control plane nodes."
  type        = string
  default     = "t3.medium"
}

variable "control_plane_volume_size" {
  description = "Root EBS volume size (GB) for control plane nodes."
  type        = number
  default     = 50
}

variable "worker_count" {
  description = "Number of worker nodes."
  type        = number
  default     = 2

  validation {
    condition     = var.worker_count >= 1 && var.worker_count <= 10
    error_message = "worker_count must be between 1 and 10."
  }
}

variable "worker_instance_type" {
  description = "EC2 instance type for worker nodes."
  type        = string
  default     = "t3.large"
}

variable "worker_volume_size" {
  description = "Root EBS volume size (GB) for worker nodes."
  type        = number
  default     = 50
}
