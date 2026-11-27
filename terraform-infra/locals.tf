locals {
  name_prefix = "${var.project_name}-${var.environment}"

  common_tags = {
    Project     = "ApexInventory"
    Environment = var.environment
    ManagedBy   = "Terraform"
    Repository  = var.github_repo
  }

  ssh_user = "ubuntu"
}
