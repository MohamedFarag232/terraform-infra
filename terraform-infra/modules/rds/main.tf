# ==============================================================================
# RDS PostgreSQL 16 - Apex Inventory
# ==============================================================================

# ------------------------------------------------------------------------------
# Secrets Manager - Master Credentials (Admin Only)
# ------------------------------------------------------------------------------

resource "random_password" "master" {
  length           = 32
  special          = true
  override_special = "!#$%^&*()-_=+"
}

resource "aws_secretsmanager_secret" "rds" {
  name                    = "${var.name_prefix}-rds-master-credentials"
  description             = "RDS PostgreSQL master credentials (admin only - never used by apps)"
  recovery_window_in_days = var.secret_recovery_window_days

  tags = { Name = "${var.name_prefix}-rds-master-credentials" }
}

resource "aws_secretsmanager_secret_version" "rds" {
  secret_id = aws_secretsmanager_secret.rds.id
  secret_string = jsonencode({
    username = var.master_username
    password = random_password.master.result
    engine   = "postgres"
    host     = aws_db_instance.main.address
    port     = aws_db_instance.main.port
    dbname   = var.database_name
  })
}

# ------------------------------------------------------------------------------
# Secrets Manager - Dedicated Application Secret Containers
# Populated idempotently by scripts/init-rds-databases.sh from Bastion.
# ------------------------------------------------------------------------------

resource "aws_secretsmanager_secret" "inventory_app" {
  name                    = "${var.name_prefix}-inventory-db-credentials"
  description             = "RDS PostgreSQL credentials for inventory_app (inventory_db only)"
  recovery_window_in_days = var.secret_recovery_window_days

  tags = { Name = "${var.name_prefix}-inventory-db-credentials" }
}

resource "aws_secretsmanager_secret" "notification_app" {
  name                    = "${var.name_prefix}-notification-db-credentials"
  description             = "RDS PostgreSQL credentials for notification_app (notification_db only)"
  recovery_window_in_days = var.secret_recovery_window_days

  tags = { Name = "${var.name_prefix}-notification-db-credentials" }
}

# ------------------------------------------------------------------------------
# Enhanced Monitoring IAM Role (when monitoring_interval > 0)
# ------------------------------------------------------------------------------

resource "aws_iam_role" "rds_monitoring" {
  count = var.monitoring_interval > 0 ? 1 : 0

  name = "${var.name_prefix}-rds-monitoring-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "monitoring.rds.amazonaws.com"
        }
        Action = "sts:AssumeRole"
      }
    ]
  })

  tags = { Name = "${var.name_prefix}-rds-monitoring-role" }
}

resource "aws_iam_role_policy_attachment" "rds_monitoring" {
  count = var.monitoring_interval > 0 ? 1 : 0

  role       = aws_iam_role.rds_monitoring[0].name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonRDSEnhancedMonitoringRole"
}

# ------------------------------------------------------------------------------
# DB Subnet Group
# ------------------------------------------------------------------------------

resource "aws_db_subnet_group" "main" {
  name       = "${var.name_prefix}-db-subnet-group"
  subnet_ids = var.private_db_subnet_ids

  tags = { Name = "${var.name_prefix}-db-subnet-group" }
}

# ------------------------------------------------------------------------------
# DB Parameter Group
# ------------------------------------------------------------------------------

resource "aws_db_parameter_group" "main" {
  name   = "${var.name_prefix}-pg16-params"
  family = "postgres16"

  parameter {
    name  = "log_connections"
    value = "1"
  }

  parameter {
    name  = "log_disconnections"
    value = "1"
  }

  parameter {
    name  = "log_statement"
    value = "ddl"
  }

  parameter {
    name         = "shared_preload_libraries"
    value        = "pg_stat_statements"
    apply_method = "pending-reboot"
  }

  tags = { Name = "${var.name_prefix}-pg16-params" }
}

# ------------------------------------------------------------------------------
# RDS Instance
# ------------------------------------------------------------------------------

resource "aws_db_instance" "main" {
  identifier = "${var.name_prefix}-postgres"

  engine                = "postgres"
  engine_version        = "16"
  instance_class        = var.instance_class
  allocated_storage     = var.allocated_storage
  max_allocated_storage = var.max_allocated_storage
  storage_type          = "gp3"
  storage_encrypted     = true

  db_name  = var.database_name
  username = var.master_username
  password = random_password.master.result

  db_subnet_group_name   = aws_db_subnet_group.main.name
  vpc_security_group_ids = [var.rds_sg_id]
  parameter_group_name   = aws_db_parameter_group.main.name

  multi_az            = var.multi_az
  publicly_accessible = false

  backup_retention_period = var.backup_retention_period
  backup_window           = "03:00-04:00"
  maintenance_window      = "Mon:04:00-Mon:05:00"

  deletion_protection       = var.deletion_protection
  skip_final_snapshot       = false
  final_snapshot_identifier = "${var.name_prefix}-final-snapshot"
  copy_tags_to_snapshot     = true

  monitoring_interval          = var.monitoring_interval
  monitoring_role_arn          = var.monitoring_interval > 0 ? aws_iam_role.rds_monitoring[0].arn : null
  performance_insights_enabled = var.performance_insights_enabled

  enabled_cloudwatch_logs_exports = ["postgresql", "upgrade"]

  tags = {
    Name = "${var.name_prefix}-postgres"
  }

  lifecycle {
    prevent_destroy = false
  }
}
