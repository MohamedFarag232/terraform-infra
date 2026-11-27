# Apex Inventory — Production Readiness Checklist

Complete every item below before running `terraform apply` or opening production traffic:

1. **External Prerequisites (`terraform.tfvars`)**
   - [ ] `alb_origin_domain` and matching `alb_acm_certificate_arn` configured.
   - [ ] `notification_lambda_zip_path` (or `notification_lambda_s3_bucket` + `notification_lambda_s3_key`) points to a real build artifact.
   - [ ] `jwt_issuer` and `jwt_audience` set from the actual identity provider.
   - [ ] `cors_allowed_origins` set to explicit trusted frontend origins (no `*`).
   - [ ] `github_repo`, `github_deploy_branch`, and `ecr_repository_arns` configured.
   - [ ] `alarm_notification_emails` configured if email alerts are desired.

2. **Terraform Remote State**
   - [ ] `bootstrap/state-backend/` applied out-of-band to create encrypted S3 state bucket.
   - [ ] `terraform.tf` updated from `terraform.tf.s3-backend.example` and migrated via `terraform init -migrate-state`.

3. **Human-Reviewed Infrastructure Provisioning**
   - [ ] `terraform plan` reviewed by an engineer before `terraform apply`.
   - [ ] SNS email subscription confirmation links clicked by recipients.

4. **Post-Apply Initialization & Configuration**
   - [ ] `scripts/init-rds-databases.sh` executed from Bastion via SSM (creating `inventory_db`, `notification_db`, `inventory_app`, `notification_app`, and populating Secrets Manager).
   - [ ] `ansible-playbook` run in order: `01-common-cloudwatch.yml`, `02-k3s-cluster.yml`, `03-ingress-nginx.yml`, `04-monitoring-stack.yml`.
   - [ ] EBS CSI volumes (`ebs-gp3`) bound for Prometheus and Grafana.

5. **Application Deployment & Verification**
   - [ ] `inventory-db-credentials` Kubernetes Secret created in namespace `apex-inventory` from `inventory_db_secret_arn`.
   - [ ] `k8s/inventory-service/` manifests updated with real ECR image and applied.
   - [ ] `frontend/dist/` built and uploaded to `s3_frontend_bucket_name` and CloudFront `/*` invalidated.
   - [ ] End-to-end tests passed: SPA routing, `/api/v1/*` with `X-Origin-Verify` + `Authorization` + `X-Branch-Id`, `/api/notifications*` with JWT, and direct ALB access returning HTTP `403`.
