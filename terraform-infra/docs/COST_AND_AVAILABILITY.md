# Cost & Availability Trade-Offs

## High Availability Baseline (Production)

- **3 K3s Control Plane Nodes (`t3.medium`) + Internal NLB**: Spread across 3 Availability Zones with embedded etcd quorum and an internal Network Load Balancer on TCP `6443`. Tolerates 1 AZ/node failure without losing Kubernetes API availability or requiring worker/bastion kubeconfig rewrites.
- **2+ K3s Worker Nodes (`t3.large`)**: Spread across AZs for application pod redundancy.
- **Multi-AZ Amazon RDS PostgreSQL 16 (`db.t4g.medium`)**: Synchronous standby replica in a second AZ with automatic failover.
- **Application Load Balancer**: Multi-AZ across public subnets, restricted to CloudFront origin-facing IPs and authenticated with `X-Origin-Verify`.
- **CloudFront + S3**: Edge-cached static SPA with Origin Access Control.
- **Bastion (`t3.small`)**: Single jumpbox in a public subnet using AWS SSM Session Manager.

## NAT Gateway vs. VPC Interface Endpoints

1. **NAT Gateway Strategy (`nat_strategy`)**:
   - `per_az` (default for production): 3 NAT Gateways and 3 Elastic IPs (one per AZ). Provides strict AZ-level resilience for private application subnets and avoids cross-AZ NAT data transfer charges.
   - `single`: 1 NAT Gateway and 1 Elastic IP. Saves ~66% of fixed NAT Gateway hourly costs, but introduces a single-AZ failure domain for outbound internet traffic from all private application subnets. Do not treat `single` as fully AZ-resilient.
2. **VPC Interface Endpoints (`enable_vpc_endpoints = true`)**:
   - Creates 7 interface endpoints (`ssm`, `ssmmessages`, `ec2messages`, `logs`, `ecr.api`, `ecr.dkr`, `secretsmanager`) across private application subnets (up to 21 ENIs across 3 AZs), plus a free S3 Gateway Endpoint.
   - **Why both NAT and VPC Endpoints exist**: Interface endpoints keep AWS control-plane, ECR image pulls, CloudWatch Logs, and Secrets Manager traffic on the private AWS backbone (avoiding NAT per-GB processing fees and allowing SSM/Secrets Manager access even if a NAT Gateway is degraded). NAT Gateways remain required for non-AWS outbound traffic such as Ubuntu `apt` updates, K3s/Helm chart downloads, and external integrations.
   - If strict cost reduction is prioritized over private-backbone isolation, `enable_vpc_endpoints` can be set to `false` to route AWS API traffic through NAT Gateways instead (with the free S3 Gateway Endpoint always retained).

## Other Major Cost Drivers

- **EC2 Compute & gp3 EBS**: 3 Control Planes (`t3.medium`), 2+ Workers (`t3.large`), 1 Bastion (`t3.small`).
- **RDS Multi-AZ**: Doubles compute/storage cost compared to Single-AZ, plus Enhanced Monitoring and Performance Insights.
- **Load Balancers**: 1 public ALB + 1 internal NLB.
- **Usage-Based**: CloudFront, API Gateway, Lambda, CloudWatch Logs (retention configurable via `cloudwatch_log_retention_days`, default `30`), and Secrets Manager (3 secrets).
