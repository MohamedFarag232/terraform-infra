output "control_plane_instance_ids" {
  description = "EC2 instance IDs of control plane nodes."
  value       = aws_instance.control_plane[*].id
}

output "control_plane_instance_arns" {
  description = "EC2 instance ARNs of control plane nodes."
  value       = aws_instance.control_plane[*].arn
}

output "control_plane_private_ips" {
  description = "Private IP addresses of control plane nodes."
  value       = aws_instance.control_plane[*].private_ip
}

output "k3s_api_nlb_dns_name" {
  description = "Internal DNS name of the K3s Kubernetes API NLB."
  value       = aws_lb.k3s_api.dns_name
}

output "k3s_api_nlb_arn" {
  description = "ARN of the K3s Kubernetes API NLB."
  value       = aws_lb.k3s_api.arn
}

output "worker_instance_ids" {
  description = "EC2 instance IDs of worker nodes."
  value       = aws_instance.worker[*].id
}

output "worker_private_ips" {
  description = "Private IP addresses of worker nodes."
  value       = aws_instance.worker[*].private_ip
}

output "ami_id" {
  description = "AMI ID used for all instances."
  value       = data.aws_ami.ubuntu.id
}
