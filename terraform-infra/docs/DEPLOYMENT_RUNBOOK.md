# Apex Inventory — Deployment Runbook

Follow this exact sequence for a controlled, human-reviewed deployment:

## Step 1: Bootstrap Remote State (Out-of-Band)
1. `cd bootstrap/state-backend`
2. Run `terraform init`, `terraform plan -var="state_bucket_name=<unique-name>"`, and `terraform apply` (human operator).
3. Copy `terraform.tf.s3-backend.example` into `terraform.tf` with the created bucket name, then run `terraform init -migrate-state` in `terraform-infra/`.

## Step 2: Plan & Provision Core Infrastructure
1. Copy `terraform.tfvars.example` to `terraform.tfvars` and supply all required external values.
2. Run `terraform init`, `terraform plan -out=tfplan`, review every resource change, and run `terraform apply tfplan` (delete `tfplan` afterward).
3. Confirm SNS email subscriptions from `alarm_notification_emails`.

## Step 3: Initialize RDS Logical Databases & App Secrets
1. Connect to the Bastion via SSM:
   `aws ssm start-session --target <bastion_instance_id>`
2. Run:
   `./scripts/init-rds-databases.sh <rds_secret_arn> <inventory_db_secret_arn> <notification_db_secret_arn> <aws_region>`

## Step 4: Configure EC2, K3s HA, Ingress, and Monitoring (Ansible over SSM)
1. Install collections: `ansible-galaxy collection install -r ansible/requirements.yml`
2. Run playbooks sequentially:
   - `ansible-playbook -i ansible/inventory/hosts.ini ansible/playbooks/01-common-cloudwatch.yml`
   - `ansible-playbook -i ansible/inventory/hosts.ini ansible/playbooks/02-k3s-cluster.yml`
   - `ansible-playbook -i ansible/inventory/hosts.ini ansible/playbooks/03-ingress-nginx.yml`
   - `ansible-playbook -i ansible/inventory/hosts.ini ansible/playbooks/04-monitoring-stack.yml`

## Step 5: Deploy Applications & Verify
1. Create Kubernetes Secret `inventory-db-credentials` in namespace `apex-inventory` using `inventory_db_secret_arn`.
2. Replace `IMAGE_PLACEHOLDER` in `k8s/inventory-service/deployment.yaml` and apply `k8s/inventory-service/`.
3. Run `.github/workflows/frontend-deploy.yml` (or sync `frontend/dist/` and invalidate CloudFront `/*`).
4. Verify private Grafana via Bastion SSM port forwarding:
   `kubectl -n monitoring port-forward svc/kube-prometheus-stack-grafana 3000:80`
