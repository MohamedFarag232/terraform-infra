# Apex Inventory - Security Review

## 1. Trust Boundaries & Public Entry Points

- **Public Internet**: Only CloudFront (`/*`, `/api/v1/*`, `/api/notifications*`) and the Bastion host (no SSH port 22 open by default; accessed via AWS SSM Session Manager) are internet-facing.
- **ALB Protection**: ALB Security Group ingress on ports 80/443 is restricted to the AWS-managed `com.amazonaws.global.cloudfront.origin-facing` prefix list. Additionally, ALB listeners default to HTTP `403` and only forward requests carrying the `X-Origin-Verify` secret header injected by CloudFront.
- **Production TLS Enforcement**: Lifecycle preconditions block production deployments missing `alb_acm_certificate_arn` or `alb_origin_domain`, preventing silent HTTP fallback.

## 2. Network & Security Group Isolation (`modules/security`)

- K3s Control Plane and Worker nodes have no public IP addresses.
- etcd ports `2379-2380` are open only between Control Plane nodes.
- Kubernetes API port `6443` is open only from Bastion SG, Worker SG, Control Plane SG, and `private_app_subnet_cidrs` (for internal NLB health checks).
- RDS port `5432` is open only from Worker SG, Lambda SG, and Bastion SG.
- Lambda egress is restricted to RDS SG (`5432`) and VPC CIDR (`443` for VPC endpoints).
- **Egress Trade-Off**: Bastion, Control Plane, and Worker SGs allow outbound `0.0.0.0/0` so nodes can fetch Ubuntu `apt` updates, K3s binaries, and Helm charts without maintaining brittle external IP allowlists.

## 3. IAM & GitHub Actions OIDC (`modules/iam` + `main.tf`)

- **Separate Plan and Deploy Roles**: `github_plan` is read-only (`Describe*`/`Get*`/`List*`); `github_deploy` is restricted to `repo:<owner/repo>:ref:refs/heads/<branch>` with audience `sts.amazonaws.com`.
- **Scoped Deploy Permissions**: `aws_iam_role_policy.github_deploy_scoped` restricts S3 access to the frontend bucket ARN, CloudFront invalidations to the distribution ARN, and `ssm:SendCommand` to the K3s Control Plane instance ARNs and `AWS-RunShellScript`.
- **Justified Wildcard (`Resource = "*"`)**: Only `ecr:GetAuthorizationToken` (AWS API requirement) and read-only `Describe*`/`List*` actions in the Plan role use `Resource = "*"`.
- **Database Credential Isolation**: Master secret is readable only by Bastion; `inventory_app` secret is readable only by K3s; `notification_app` secret is readable only by Lambda.

## 4. Remaining Risks

1. **Terraform State Secrets**: `random_password.master` and `random_password.origin_verify` reside in Terraform state. Migrate from `backend "local"` to the encrypted S3 remote state bucket (`bootstrap/state-backend/`) with strict IAM access before production `apply`.
2. **External Application Prerequisites**: Production API Gateway JWT authorization and non-wildcard CORS depend on the external `jwt_issuer`, `jwt_audience`, and `cors_allowed_origins` values supplied at deployment time.
