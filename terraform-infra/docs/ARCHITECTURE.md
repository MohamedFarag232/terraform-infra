# Apex Inventory - AWS Infrastructure Architecture

## 1. High-Level Request Flow

Amazon CloudFront is the single public entry point for Apex Inventory:

1. **Static SPA (`/*`)**: Routed to a private Amazon S3 bucket via CloudFront Origin Access Control (OAC). A CloudFront Function rewrites extensionless routes to `/index.html` only on the S3 behavior.
2. **Inventory API (`/api/v1/*`)**: Routed over HTTPS (caching disabled, `Authorization`, `X-Branch-Id`, `Content-Type`, and query strings forwarded) to an internet-facing Application Load Balancer (ALB). CloudFront injects the `X-Origin-Verify` secret header; the ALB rejects requests missing this header with HTTP `403`. The ALB forwards verified requests to K3s Worker nodes on NodePort `30080`, where `ingress-nginx` routes `/api/v1` to the `inventory-service` Pods.
3. **Notification API (`/api/notifications*`)**: Routed over HTTPS (caching disabled) to Amazon API Gateway HTTP API v2. API Gateway validates RS256 JWT tokens via its JWT Authorizer and invokes the VPC-attached Notification Lambda function.

## 2. Network Architecture (`modules/networking`)

- **VPC**: `10.0.0.0/16` with DNS support and hostnames enabled across 3 Availability Zones.
- **Public Subnets (`10.0.1.0/24`, `10.0.2.0/24`, `10.0.3.0/24`)**: Houses the ALB, Bastion host, and NAT Gateways (`per_az` default for strict AZ resilience, or `single` for cost savings).
- **Private Application Subnets (`10.0.10.0/24`, `10.0.11.0/24`, `10.0.12.0/24`)**: Houses 3 K3s Control Plane nodes, internal K3s API NLB, 2+ K3s Worker nodes, Lambda VPC ENIs, and VPC Interface Endpoints (`ssm`, `ssmmessages`, `ec2messages`, `logs`, `ecr.api`, `ecr.dkr`, `secretsmanager`).
- **Private Database Subnets (`10.0.20.0/24`, `10.0.21.0/24`, `10.0.22.0/24`)**: Isolated route table with no Internet Gateway or NAT Gateway route. Houses Multi-AZ Amazon RDS PostgreSQL 16.
- **S3 Gateway Endpoint**: Attached to all route tables for zero-cost private S3 access.

## 3. K3s High Availability & Internal NLB (`modules/compute`)

- **3 Control Plane Nodes (`t3.medium`, 50 GB gp3 encrypted EBS, IMDSv2)** distributed across 3 AZs running embedded etcd quorum.
- **Internal Network Load Balancer** in `private_app` subnets listening on TCP `6443`, forwarding to all 3 Control Plane nodes. Workers and Bastion `kubeconfig` connect to the internal NLB DNS name rather than a single Control Plane IP.
- **2+ Worker Nodes (`t3.large`, 50 GB gp3 encrypted EBS, IMDSv2)** distributed across AZs running `ingress-nginx` (NodePort `30080`), application workloads, and monitoring agents.
- **Capacity Note**: `t3.medium` is a starting size for Control Plane nodes; production etcd latency and memory usage must be load-tested and monitored via Prometheus/CloudWatch.

## 4. Database & Secrets Isolation (`modules/rds`)

- **Multi-AZ PostgreSQL 16 (`db.t4g.medium`)** with gp3 encrypted autoscaling storage (20–100 GB), 7-day automated backups, deletion protection, final snapshot, Enhanced Monitoring (60s), Performance Insights, and CloudWatch log exports.
- **Three Separate Secrets Manager Secrets**:
  1. Master secret (`dbadmin`) — readable only by Bastion during initialization.
  2. `inventory_app` secret (`inventory_db` only) — readable by K3s nodes.
  3. `notification_app` secret (`notification_db` only) — readable by Notification Lambda.

## 5. Observability (`modules/monitoring` + Ansible)

- **CloudWatch**: Log groups for EC2 syslog, auth, Kubernetes, K3s service, Lambda, and API Gateway; CloudWatch Agent for memory, disk, and OS logs; EC2 and RDS alarms wired to an SNS topic.
- **Kubernetes**: `kube-prometheus-stack` (Prometheus with 20Gi persistent storage, Grafana with 5Gi persistent storage, Node Exporter, `kube-state-metrics`) exposed via `ClusterIP` only (accessed via Bastion SSM port forwarding), plus Fluent Bit shipping container logs to CloudWatch.
