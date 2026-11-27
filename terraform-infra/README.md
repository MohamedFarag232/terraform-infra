# Apex Inventory - Production AWS Infrastructure (Terraform)

Production-oriented AWS infrastructure for **Apex Inventory**, built with modular Terraform, Ansible, and GitHub Actions OIDC.

## Architecture Overview

- **Networking (`modules/networking`)**: Multi-AZ VPC (`10.0.0.0/16`) across 3 Availability Zones with Public, Private Application, and isolated Private Database subnets, configurable NAT Gateway strategy (`per_az` default for strict AZ resilience, or `single` for cost optimization), S3 Gateway Endpoint, and VPC Interface Endpoints (SSM, ECR, CloudWatch Logs, Secrets Manager).
- **Security (`modules/security`)**: Least-privilege Security Groups for ALB (restricted to CloudFront origin-facing managed prefix list), Bastion, K3s Control Plane (including internal NLB health checks), K3s Workers, Lambda, and RDS.
- **IAM & OIDC (`modules/iam` + scoped deploy policy in `main.tf`)**: Separate least-privilege IAM roles for K3s EC2 nodes (`inventory_app` secret + scoped ECR pull), Bastion (SSM + DB init secrets), Lambda (`notification_app` secret), GitHub Actions Plan (read-only), and GitHub Actions Deploy (scoped to frontend S3 bucket, CloudFront distribution ARN, and K3s Control Plane instances).
- **Compute & K3s HA (`modules/compute`)**: Self-managed K3s cluster on Ubuntu 24.04 EC2 in private application subnets (3 Control Plane nodes with embedded etcd HA behind an **Internal Network Load Balancer** on TCP `6443`, 2+ Worker nodes, gp3 encrypted EBS, IMDSv2 required).
- **ALB (`modules/alb`)**: Internet-facing Application Load Balancer forwarding `/api/v1/*` to K3s Worker NodePort (`30080`), protected by CloudFront prefix list ingress and `X-Origin-Verify` custom header validation, with production HTTPS/ACM enforcement.
- **Frontend (`modules/cloudfront_s3`)**: Private S3 bucket (OAC only, versioning, encryption) + CloudFront distribution routing `/*` to S3 (with SPA rewrite function), `/api/v1/*` to ALB (HTTPS-only in production with `X-Origin-Verify`), and `/api/notifications*` to API Gateway using a restrictive API origin request policy.
- **Database (`modules/rds`)**: Multi-AZ Amazon RDS PostgreSQL 16 in isolated database subnets, separate Secrets Manager secrets for master (`dbadmin`), `inventory_app`, and `notification_app`, gp3 autoscaling storage, automated backups, Enhanced Monitoring, and CloudWatch log exports.
- **Notification Service (`modules/lambda_apigw`)**: VPC-attached AWS Lambda + HTTP API Gateway v2 with mandatory production JWT authorizer, non-wildcard CORS, and artifact validation.
- **Bastion (`modules/bastion`)**: Public-subnet Bastion host with AWS SSM Session Manager (no public SSH by default), pre-installed with `aws`, `kubectl`, `helm`, and `psql`.
- **Monitoring (`modules/monitoring`)**: CloudWatch Log Groups, SSM Parameter for CloudWatch Agent, EC2/RDS metric alarms wired to SNS, plus Prometheus, Grafana (ClusterIP + persistent storage), Node Exporter, and Fluent Bit deployed inside K3s via Ansible.
- **Reports Storage (`modules/s3`)**: Dedicated private, encrypted, versioned S3 bucket for inventory reports and backups.

## Local Validation

```bash
cd terraform-infra
terraform fmt -check -recursive
terraform init -backend=false
terraform validate
bash -n scripts/init-rds-databases.sh
```

See [docs/DEPLOYMENT_GUIDE.md](docs/DEPLOYMENT_GUIDE.md), [docs/COST_AND_AVAILABILITY.md](docs/COST_AND_AVAILABILITY.md), and [docs/MISSING_REQUIREMENTS.md](docs/MISSING_REQUIREMENTS.md) for deployment, remote state migration, cost analysis, and application integration contracts.
