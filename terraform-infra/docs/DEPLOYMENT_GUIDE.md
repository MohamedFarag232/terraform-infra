# Apex Inventory - Production Deployment & Integration Guide

## 1. Remote Terraform State Bootstrap (Recommended Before Production Apply)

The repository defaults to `backend "local"` in `terraform.tf` so local validation works without AWS credentials. Before a real production deployment, bootstrap a dedicated encrypted S3 state bucket (versioned, public access blocked, SSL-only bucket policy) and migrate state:

1. Create the state bucket in your AWS account out-of-band (or via a separate bootstrap configuration). Do not hardcode AWS account IDs in Git.
2. Update `terraform.tf` to use the S3 backend with Terraform 1.10+ native S3 state locking (`use_lockfile = true`):
   ```hcl
   terraform {
     backend "s3" {
       bucket       = "your-unique-apex-inventory-tfstate-bucket"
       key          = "production/terraform.tfstate"
       region       = "us-east-1"
       encrypt      = true
       use_lockfile = true
     }
   }
   ```
3. Back up any existing local `terraform.tfstate`, then run `terraform init -migrate-state`.

## 2. Deployment Sequence

1. **Terraform Infrastructure Provisioning (Human-Reviewed)**
   - Copy `terraform.tfvars.example` to `terraform.tfvars` and supply all required external values (ACM certificate ARNs, `alb_origin_domain`, `notification_lambda_zip_path` or S3 artifact, `jwt_issuer`, `jwt_audience`, `cors_allowed_origins`, `github_repo`).
   - Run `terraform init`, `terraform plan`, and review the plan before running `terraform apply`.
   - Note outputs: `bastion_instance_id`, `rds_secret_arn`, `inventory_db_secret_arn`, `notification_db_secret_arn`, `k3s_api_nlb_dns_name`, `s3_frontend_bucket_name`, `cloudfront_distribution_id`, `alarm_sns_topic_arn`, `github_plan_role_arn`, `github_deploy_role_arn`.
   - Note on SNS: If `alarm_notification_emails` is populated, each recipient must click the AWS SNS confirmation link in their inbox before alarm emails are delivered.

2. **Bastion SSM Access & RDS Database Initialization**
   - Connect to the Bastion via AWS SSM Session Manager (no public SSH required):
     ```bash
     aws ssm start-session --target <bastion_instance_id>
     ```
   - Run `scripts/init-rds-databases.sh` from the Bastion:
     ```bash
     ./scripts/init-rds-databases.sh <rds_secret_arn> <inventory_db_secret_arn> <notification_db_secret_arn> <aws_region>
     ```
   - The script reads master credentials from Secrets Manager via `.pgpass`, creates `inventory_app` and `notification_app` roles idempotently, creates `inventory_db` and `notification_db`, revokes `PUBLIC` and cross-database access, and stores application credentials in their dedicated Secrets Manager secrets without rotating existing passwords unless `--rotate` is explicitly passed.

3. **Ansible Setup & K3s Cluster Bootstrap (over SSM)**
   - Ensure the AWS Session Manager plugin for AWS CLI is installed on the operator/Ansible control host.
   - Install required Ansible collections:
     ```bash
     ansible-galaxy collection install -r ansible/requirements.yml
     ```
   - Run playbooks in order against the Terraform-generated inventory (`ansible/inventory/hosts.ini`):
     ```bash
     ansible-playbook -i ansible/inventory/hosts.ini ansible/playbooks/01-common-cloudwatch.yml
     ansible-playbook -i ansible/inventory/hosts.ini ansible/playbooks/02-k3s-cluster.yml
     ansible-playbook -i ansible/inventory/hosts.ini ansible/playbooks/03-ingress-nginx.yml
     ansible-playbook -i ansible/inventory/hosts.ini ansible/playbooks/04-monitoring-stack.yml
     ```
   - `02-k3s-cluster.yml` initializes `control_plane[0]` with `--cluster-init` and TLS SAN for the internal NLB (`k3s_api_nlb_dns_name`), waits for the NLB on port `6443`, joins secondary Control Planes and Workers via the internal NLB, and copies kubeconfig to the Bastion.
   - `03-ingress-nginx.yml` installs `ingress-nginx` exposed on NodePort `30080` so `/healthz` responds to ALB health checks.
   - `04-monitoring-stack.yml` deploys `kube-prometheus-stack` (ClusterIP only, persistent storage, resource limits) and `fluent-bit` (shipping container logs to CloudWatch).

4. **ALB DNS & CloudFront Verification**
   - Create a DNS record for `alb_origin_domain` pointing to `alb_dns_name` matching `alb_acm_certificate_arn`.
   - If using `cloudfront_custom_domain`, create the DNS CNAME and validate the `us-east-1` ACM certificate.

5. **Application Deployment & Private Grafana Access**
   - Deploy the Inventory Service to K3s and Notification Lambda artifact.
   - Publish `frontend/dist/` to `s3_frontend_bucket_name` and invalidate `/*` on `cloudfront_distribution_id`.
   - Access Grafana privately via Bastion SSM port forwarding:
     ```bash
     aws ssm start-session --target <bastion_instance_id>
     kubectl -n monitoring port-forward svc/kube-prometheus-stack-grafana 3000:80
     ```

## 3. Application Integration Contract

Because application source code is outside this repository, the application teams must provide:

- **Inventory Service (Java 21 / Spring Boot 3+)**:
  - ECR repository URI and immutable Docker image tag.
  - Kubernetes Deployment, Service, and `ingress-nginx` Ingress manifest routing `/api/v1/*` to the service.
  - Spring Boot database configuration reading `inventory_db_secret_arn` (never master secret).
  - If Prometheus scraping is desired, expose `/actuator/prometheus` on a Service with label `app: inventory-service` (configurable via `inventory_service_app_label`) and port name `http` (configurable via `inventory_service_metrics_port`).
- **Notification Service (Lambda)**:
  - Runtime (`nodejs20.x` or `java21`), handler, and ZIP artifact (`notification_lambda_zip_path` or S3 bucket/key).
  - Application reads `NOTIFICATION_DB_SECRET` (`notification_db_secret_arn`), `NOTIFICATION_DB_HOST`, `NOTIFICATION_DB_PORT`, `NOTIFICATION_DB_NAME`, and `NOTIFICATION_DB_USER`.
  - JWT `jwt_issuer` and `jwt_audience` from the authentication provider, plus exact API Gateway route definitions if different from `/api/notifications*`.
- **Frontend (React / Vite)**:
  - `frontend/package.json` and `package-lock.json` building to `frontend/dist/` via `npm ci && npm run build`.
  - API calls using relative paths `/api/v1/*` and `/api/notifications*` routed through CloudFront.
