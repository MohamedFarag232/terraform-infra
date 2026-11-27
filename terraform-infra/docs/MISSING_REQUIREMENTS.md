# Missing Requirements & External Prerequisites

This workspace (`d:\depi final`) contains only the infrastructure repository (`terraform-infra/`). Application source code and external AWS prerequisites are not present, so no application code, fake Lambda artifacts, or fabricated certificates were created.

Production deployment (`environment = "production"`) enforces preconditions and requires the following inputs in `terraform.tfvars`:

1. **ALB Custom Domain & ACM Certificate (`alb_origin_domain`, `alb_acm_certificate_arn`)**
   - Required by production preconditions in `modules/alb` and `modules/cloudfront_s3`.
   - Provision an ACM certificate in `var.aws_region` matching `alb_origin_domain` and create a DNS record pointing `alb_origin_domain` to `alb_dns_name`.

2. **CloudFront Custom Domain & `us-east-1` ACM Certificate (Optional)**
   - If `cloudfront_custom_domain` is set, `cloudfront_acm_certificate_arn` (in `us-east-1`, DNS-validated) is required.

3. **Notification Lambda Deployment Artifact**
   - Required by `modules/lambda_apigw` precondition: provide `notification_lambda_zip_path` or both `notification_lambda_s3_bucket` and `notification_lambda_s3_key`.
   - Confirm `notification_lambda_runtime` (`nodejs20.x` or `java21`) and `notification_lambda_handler`.

4. **API Gateway JWT Authorizer & CORS Origins**
   - Production requires non-empty `jwt_issuer` and `jwt_audience` from the actual Identity Provider / Inventory auth service.
   - Production requires explicit `cors_allowed_origins` (wildcard `["*"]` is blocked by precondition).

5. **Application Source Code & Kubernetes Manifests**
   - `frontend/` (React/Vite) for `.github/workflows/frontend-deploy.yml`.
   - Inventory Service Docker image in ECR (`ecr_repository_arns` for scoped K3s IAM pull) and Kubernetes Deployment/Service/Ingress manifests.

6. **GitHub Actions OIDC Repository & Variables**
   - Set `github_repo` (`owner/repo`) and `github_deploy_branch` in `terraform.tfvars`.
   - Configure GitHub repository variables: `AWS_TERRAFORM_PLAN_ROLE_ARN`, `AWS_DEPLOY_ROLE_ARN`, `AWS_REGION`, `S3_FRONTEND_BUCKET`, `CLOUDFRONT_DISTRIBUTION_ID`, `K3S_PRIMARY_CP_INSTANCE_ID`, `ECR_REPO_URI`.

7. **Post-Apply Database Initialization & SNS Confirmation**
   - Run `scripts/init-rds-databases.sh` from the Bastion via SSM to initialize `inventory_db`, `notification_db`, `inventory_app`, `notification_app`, and their Secrets Manager secrets.
   - Confirm any SNS email subscriptions in `alarm_notification_emails`.
