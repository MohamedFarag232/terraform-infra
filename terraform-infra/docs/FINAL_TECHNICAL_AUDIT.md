# Apex Inventory — Final Technical Audit

## 1. Scope & Files Inspected

Audited the complete repository at `D:\depi final\terraform-infra`:
- Root Terraform: `main.tf`, `variables.tf`, `outputs.tf`, `locals.tf`, `versions.tf`, `terraform.tf`, `terraform.tfvars.example`, `.gitignore`, `.terraform.lock.hcl`
- Modules: `networking`, `security`, `iam`, `compute`, `alb`, `rds`, `cloudfront_s3`, `lambda_apigw`, `bastion`, `s3`, `monitoring`
- State Bootstrap: `bootstrap/state-backend/` (`main.tf`, `variables.tf`, `outputs.tf`, `terraform.tf.s3-backend.example`)
- Ansible & Scripts: `ansible/playbooks/01-common-cloudwatch.yml` through `04-monitoring-stack.yml`, `templates/inventory.tftpl`, `scripts/init-rds-databases.sh`
- Kubernetes Templates: `k8s/inventory-service/` (`deployment.yaml`, `service.yaml`, `ingress.yaml`, `pdb.yaml`, `README.md`)
- CI/CD: `.github/workflows/terraform-ci.yml`, `frontend-deploy.yml`, `backend-ssm-deploy.yml`
- Documentation: `README.md`, `docs/ARCHITECTURE.md`, `docs/DEPLOYMENT_GUIDE.md`, `docs/SECURITY_REVIEW.md`, `docs/COST_AND_AVAILABILITY.md`, `docs/MISSING_REQUIREMENTS.md`

## 2. Confirmed Defects Found & Fixed

### [HIGH] IMDSv2 Hop Limit Allowed Pod Access to Node IAM Credentials
- **Affected File**: `modules/compute/main.tf` (control plane and worker `metadata_options`)
- **Finding**: `http_put_response_hop_limit = 2` allowed Kubernetes Pods inside K3s to reach `169.254.169.254` and assume the EC2 `k3s-role` (ECR pull, EBS CSI, CloudWatch Logs, `inventory_db` secret).
- **Fix Implemented**: Changed `http_put_response_hop_limit = 1` on both `control_plane` and `worker` instances, and configured `fluent-bit` in `ansible/playbooks/04-monitoring-stack.yml` with `hostNetwork: true` and `dnsPolicy: ClusterFirstWithHostNet` so node-level log shipping continues to function with hop limit 1.

### [HIGH] Single-Replica `ingress-nginx` Without PodDisruptionBudget
- **Affected File**: `ansible/playbooks/03-ingress-nginx.yml`
- **Finding**: `ingress-nginx` defaulted to `replicaCount = 1` without a PDB or topology spread constraint, creating a single-node outage risk for `/api/v1/*` traffic.
- **Fix Implemented**: Configured `controller.replicaCount=2` (configurable), enabled `PodDisruptionBudget` (`minAvailable=1`), and added `topologySpreadConstraints` across worker hostnames.

### [HIGH] Monitoring Persistence Used Node-Local Storage (`local-path`)
- **Affected Files**: `ansible/playbooks/04-monitoring-stack.yml`, `modules/iam/main.tf`
- **Finding**: Prometheus (`20Gi`) and Grafana (`5Gi`) used `local-path`, tying monitoring data to a single worker node and preventing cross-node rescheduling.
- **Fix Implemented**: Attached `AmazonEBSCSIDriverPolicy` to `aws_iam_role.k3s` in `modules/iam/main.tf`, added `aws-ebs-csi-driver` Helm installation (`2.36.0`) and encrypted `ebs-gp3` `StorageClass` (`WaitForFirstConsumer`) in `04-monitoring-stack.yml`, and switched default `monitoring_storage_class` to `ebs-gp3`.

### [MEDIUM] RDS Initialization Used `PGSSLMODE=require` Without CA Verification
- **Affected File**: `scripts/init-rds-databases.sh`
- **Finding**: `PGSSLMODE=require` encrypted the connection without verifying the RDS server certificate.
- **Fix Implemented**: Updated `scripts/init-rds-databases.sh` to download the AWS RDS global CA bundle (`global-bundle.pem`), set `PGSSLMODE=verify-full`, `PGSSLROOTCERT`, and `PGCONNECT_TIMEOUT=10`.

### [LOW] `.gitignore` Did Not Exclude Binary Terraform Plan Files
- **Affected File**: `.gitignore`
- **Fix Implemented**: Added `*.tfplan` and `tfplan` to `.gitignore`.

## 3. Remaining Findings & External Blockers

- **[CRITICAL — BLOCKED BY EXTERNAL INPUT]** Missing application source code (`frontend/`, Inventory Spring Boot Docker image, Notification Lambda ZIP artifact) in `D:\depi final`.
- **[CRITICAL — BLOCKED BY EXTERNAL INPUT]** Missing production ACM certificates and custom DNS (`alb_origin_domain`, `alb_acm_certificate_arn`, optional `cloudfront_custom_domain` + `us-east-1` cert).
- **[CRITICAL — BLOCKED BY EXTERNAL INPUT]** Missing production API Gateway `jwt_issuer`, `jwt_audience`, and non-wildcard `cors_allowed_origins`.
- **[HIGH — UNRESOLVED UNTIL APPLY]** Terraform state (`backend "local"`) stores `random_password.master` and `random_password.origin_verify`; operator must bootstrap `bootstrap/state-backend/` and migrate state before production apply.
- **[MEDIUM — NOT VERIFIED LOCALLY]** `bash -n`, Python YAML parsing, and `ansible-playbook --syntax-check` could not run on this Windows host (missing `bash`/WSL, `python`, and `ansible-playbook`).
- **[INFORMATIONAL — ARCHITECTURAL LIMITATION]** Self-managed K3s on EC2 shares one IAM instance profile (`k3s-role`) across worker nodes; with `hop_limit = 1` Pods cannot query IMDS directly, and Inventory Pods must read `inventory-db-credentials` from a Kubernetes Secret created out-of-band (or via External Secrets Operator).

## 4. Readiness Level

Current Status: **Level A (Locally validated infrastructure code)** and **Level B (Prepared for a human-reviewed Terraform plan once external inputs in `docs/MISSING_REQUIREMENTS.md` are supplied)**.
Levels C (Provisioned in AWS), D (Kubernetes/Apps deployed), and E (Operational failure testing) have **NOT** been executed.
