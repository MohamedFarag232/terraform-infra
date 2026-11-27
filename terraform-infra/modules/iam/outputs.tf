output "k3s_instance_profile_name" {
  description = "Instance profile name for K3s EC2 nodes."
  value       = aws_iam_instance_profile.k3s.name
}

output "k3s_role_name" {
  description = "IAM role name for K3s EC2 nodes."
  value       = aws_iam_role.k3s.name
}

output "k3s_role_arn" {
  description = "IAM role ARN for K3s EC2 nodes."
  value       = aws_iam_role.k3s.arn
}

output "bastion_instance_profile_name" {
  description = "Instance profile name for the bastion host."
  value       = aws_iam_instance_profile.bastion.name
}

output "bastion_role_name" {
  description = "IAM role name for the bastion host."
  value       = aws_iam_role.bastion.name
}

output "lambda_role_arn" {
  description = "IAM role ARN for the Lambda function."
  value       = aws_iam_role.lambda.arn
}

output "lambda_role_name" {
  description = "IAM role name for the Lambda function."
  value       = aws_iam_role.lambda.name
}

output "github_plan_role_arn" {
  description = "IAM role ARN for GitHub Actions Terraform Plan (read-only)."
  value       = var.enable_github_oidc ? aws_iam_role.github_plan[0].arn : ""
}

output "github_deploy_role_arn" {
  description = "IAM role ARN for GitHub Actions application deployment."
  value       = var.enable_github_oidc ? aws_iam_role.github_deploy[0].arn : ""
}

output "github_deploy_role_id" {
  description = "IAM role ID for GitHub Actions application deployment."
  value       = var.enable_github_oidc ? aws_iam_role.github_deploy[0].id : ""
}
