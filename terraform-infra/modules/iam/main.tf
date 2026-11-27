# ==============================================================================
# IAM Module - Apex Inventory Production (Least-Privilege)
# ==============================================================================

data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

data "aws_iam_policy_document" "ec2_assume_role" {
  statement {
    sid     = "EC2AssumeRole"
    effect  = "Allow"
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

# ------------------------------------------------------------------------------
# K3s EC2 Role (scoped to inventory_app secret and ECR repositories)
# ------------------------------------------------------------------------------

resource "aws_iam_role" "k3s" {
  name               = "${var.name_prefix}-k3s-role"
  assume_role_policy = data.aws_iam_policy_document.ec2_assume_role.json
  tags               = { Name = "${var.name_prefix}-k3s-role" }
}

resource "aws_iam_role_policy_attachment" "k3s_ssm" {
  role       = aws_iam_role.k3s.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_role_policy_attachment" "k3s_cloudwatch" {
  role       = aws_iam_role.k3s.name
  policy_arn = "arn:aws:iam::aws:policy/CloudWatchAgentServerPolicy"
}

resource "aws_iam_role_policy_attachment" "k3s_ebs_csi" {
  role       = aws_iam_role.k3s.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonEBSCSIDriverPolicy"
}

resource "aws_iam_role_policy" "k3s_ecr_secrets" {
  name = "${var.name_prefix}-k3s-ecr-secrets"
  role = aws_iam_role.k3s.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "ECRAuthToken"
        Effect   = "Allow"
        Action   = ["ecr:GetAuthorizationToken"]
        Resource = "*" # AWS requires '*' for ecr:GetAuthorizationToken
      },
      {
        Sid    = "ECRPull"
        Effect = "Allow"
        Action = [
          "ecr:GetDownloadUrlForLayer",
          "ecr:BatchGetImage",
          "ecr:BatchCheckLayerAvailability"
        ]
        Resource = length(var.ecr_repository_arns) > 0 ? var.ecr_repository_arns : ["arn:aws:ecr:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:repository/${var.project_name}-*"]
      },
      {
        Sid      = "InventorySecretRead"
        Effect   = "Allow"
        Action   = ["secretsmanager:GetSecretValue"]
        Resource = [var.inventory_db_secret_arn]
      }
    ]
  })
}

resource "aws_iam_instance_profile" "k3s" {
  name = "${var.name_prefix}-k3s-profile"
  role = aws_iam_role.k3s.name
  tags = { Name = "${var.name_prefix}-k3s-profile" }
}

# ------------------------------------------------------------------------------
# Bastion Role (SSM + DB Initialization Secrets Access Only)
# ------------------------------------------------------------------------------

resource "aws_iam_role" "bastion" {
  name               = "${var.name_prefix}-bastion-role"
  assume_role_policy = data.aws_iam_policy_document.ec2_assume_role.json
  tags               = { Name = "${var.name_prefix}-bastion-role" }
}

resource "aws_iam_role_policy_attachment" "bastion_ssm" {
  role       = aws_iam_role.bastion.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_role_policy_attachment" "bastion_cloudwatch" {
  role       = aws_iam_role.bastion.name
  policy_arn = "arn:aws:iam::aws:policy/CloudWatchAgentServerPolicy"
}

resource "aws_iam_role_policy" "bastion_db_init_secrets" {
  name = "${var.name_prefix}-bastion-db-init-secrets"
  role = aws_iam_role.bastion.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "ReadMasterSecret"
        Effect   = "Allow"
        Action   = ["secretsmanager:GetSecretValue"]
        Resource = [var.rds_master_secret_arn]
      },
      {
        Sid    = "ManageAppSecrets"
        Effect = "Allow"
        Action = [
          "secretsmanager:GetSecretValue",
          "secretsmanager:PutSecretValue",
          "secretsmanager:DescribeSecret"
        ]
        Resource = [
          var.inventory_db_secret_arn,
          var.notification_db_secret_arn
        ]
      }
    ]
  })
}

resource "aws_iam_instance_profile" "bastion" {
  name = "${var.name_prefix}-bastion-profile"
  role = aws_iam_role.bastion.name
  tags = { Name = "${var.name_prefix}-bastion-profile" }
}

# ------------------------------------------------------------------------------
# Lambda Execution Role (Scoped strictly to notification_db secret)
# ------------------------------------------------------------------------------

data "aws_iam_policy_document" "lambda_assume_role" {
  statement {
    sid     = "LambdaAssumeRole"
    effect  = "Allow"
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "lambda" {
  name               = "${var.name_prefix}-lambda-role"
  assume_role_policy = data.aws_iam_policy_document.lambda_assume_role.json
  tags               = { Name = "${var.name_prefix}-lambda-role" }
}

resource "aws_iam_role_policy_attachment" "lambda_basic" {
  role       = aws_iam_role.lambda.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

resource "aws_iam_role_policy_attachment" "lambda_vpc" {
  role       = aws_iam_role.lambda.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaVPCAccessExecutionRole"
}

resource "aws_iam_role_policy" "lambda_secrets" {
  name = "${var.name_prefix}-lambda-secrets"
  role = aws_iam_role.lambda.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "NotificationSecretRead"
        Effect   = "Allow"
        Action   = ["secretsmanager:GetSecretValue"]
        Resource = [var.notification_db_secret_arn]
      }
    ]
  })
}

# ------------------------------------------------------------------------------
# GitHub Actions OIDC (Separate Plan and Deploy Roles)
# ------------------------------------------------------------------------------

resource "aws_iam_openid_connect_provider" "github" {
  count = var.enable_github_oidc ? 1 : 0

  url             = "https://token.actions.githubusercontent.com"
  client_id_list  = ["sts.amazonaws.com"]
  thumbprint_list = ["6938fd4d98bab03faadb97b34396831e3780aea1", "1c58a3a8518e8759bf075b76b750d4f2df264fcd"]

  tags = { Name = "${var.name_prefix}-github-oidc" }
}

data "aws_iam_policy_document" "github_plan_assume_role" {
  count = var.enable_github_oidc ? 1 : 0

  statement {
    sid     = "GitHubActionsPlanAssumeRole"
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.github[0].arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringLike"
      variable = "token.actions.githubusercontent.com:sub"
      values   = ["repo:${var.github_repo}:*"]
    }
  }
}

resource "aws_iam_role" "github_plan" {
  count = var.enable_github_oidc ? 1 : 0

  name               = "${var.name_prefix}-github-plan-role"
  assume_role_policy = data.aws_iam_policy_document.github_plan_assume_role[0].json
  tags               = { Name = "${var.name_prefix}-github-plan-role" }
}

resource "aws_iam_role_policy" "github_plan_readonly" {
  count = var.enable_github_oidc ? 1 : 0

  name = "${var.name_prefix}-github-plan-readonly"
  role = aws_iam_role.github_plan[0].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "TerraformPlanReadOnly"
        Effect = "Allow"
        Action = [
          "ec2:Describe*", "s3:GetBucketLocation", "s3:ListBucket",
          "iam:GetRole", "iam:GetPolicy", "iam:ListRolePolicies", "iam:ListAttachedRolePolicies",
          "rds:Describe*", "lambda:GetFunction", "lambda:GetPolicy",
          "apigateway:GET", "cloudfront:GetDistribution", "elasticloadbalancing:Describe*",
          "secretsmanager:DescribeSecret", "sns:GetTopicAttributes", "logs:DescribeLogGroups"
        ]
        Resource = "*" # Read-only Describe/List APIs for Terraform plan
      }
    ]
  })
}

data "aws_iam_policy_document" "github_deploy_assume_role" {
  count = var.enable_github_oidc ? 1 : 0

  statement {
    sid     = "GitHubActionsDeployAssumeRole"
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.github[0].arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values   = ["repo:${var.github_repo}:ref:refs/heads/${var.github_deploy_branch}"]
    }
  }
}

resource "aws_iam_role" "github_deploy" {
  count = var.enable_github_oidc ? 1 : 0

  name               = "${var.name_prefix}-github-deploy-role"
  assume_role_policy = data.aws_iam_policy_document.github_deploy_assume_role[0].json
  tags               = { Name = "${var.name_prefix}-github-deploy-role" }
}
