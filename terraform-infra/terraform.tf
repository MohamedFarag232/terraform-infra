# Backend configuration
# Default: local state for initial setup.
# For team/production use, migrate to an S3 backend with DynamoDB locking.
terraform {
  backend "local" {
    path = "terraform.tfstate"
  }
}
