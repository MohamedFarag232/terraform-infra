output "alb_sg_id" {
  description = "Security Group ID for the ALB."
  value       = aws_security_group.alb.id
}

output "bastion_sg_id" {
  description = "Security Group ID for the Bastion host."
  value       = aws_security_group.bastion.id
}

output "control_plane_sg_id" {
  description = "Security Group ID for the K3s Control Plane."
  value       = aws_security_group.control_plane.id
}

output "worker_sg_id" {
  description = "Security Group ID for K3s Workers."
  value       = aws_security_group.worker.id
}

output "lambda_sg_id" {
  description = "Security Group ID for the Lambda function."
  value       = aws_security_group.lambda.id
}

output "rds_sg_id" {
  description = "Security Group ID for the RDS instance."
  value       = aws_security_group.rds.id
}
