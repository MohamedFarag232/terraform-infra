# ==============================================================================
# Monitoring Module - CloudWatch Alarms, SNS, Log Groups, Agent Config
# ==============================================================================

# ------------------------------------------------------------------------------
# SNS Topic for CloudWatch Alarm Notifications
# ------------------------------------------------------------------------------

resource "aws_sns_topic" "alarms" {
  count = var.enable_alarms ? 1 : 0

  name = "${var.name_prefix}-cloudwatch-alarms"

  tags = { Name = "${var.name_prefix}-cloudwatch-alarms" }
}

resource "aws_sns_topic_subscription" "email" {
  count = var.enable_alarms ? length(var.alarm_notification_emails) : 0

  topic_arn = aws_sns_topic.alarms[0].arn
  protocol  = "email"
  endpoint  = var.alarm_notification_emails[count.index]
}

# ------------------------------------------------------------------------------
# CloudWatch Log Groups
# ------------------------------------------------------------------------------

resource "aws_cloudwatch_log_group" "ec2_syslog" {
  name              = "/${var.project_name}/${var.environment}/ec2/syslog"
  retention_in_days = var.log_retention_days

  tags = { Name = "${var.name_prefix}-ec2-syslog" }
}

resource "aws_cloudwatch_log_group" "ec2_auth" {
  name              = "/${var.project_name}/${var.environment}/ec2/auth"
  retention_in_days = var.log_retention_days

  tags = { Name = "${var.name_prefix}-ec2-auth" }
}

resource "aws_cloudwatch_log_group" "kubernetes" {
  name              = "/${var.project_name}/${var.environment}/kubernetes"
  retention_in_days = var.log_retention_days

  tags = { Name = "${var.name_prefix}-kubernetes-logs" }
}

resource "aws_cloudwatch_log_group" "k3s_service" {
  name              = "/${var.project_name}/${var.environment}/k3s/service"
  retention_in_days = var.log_retention_days

  tags = { Name = "${var.name_prefix}-k3s-service-logs" }
}

# ------------------------------------------------------------------------------
# SSM Parameter: CloudWatch Agent Configuration
# ------------------------------------------------------------------------------

resource "aws_ssm_parameter" "cloudwatch_agent_config" {
  name        = "/${var.name_prefix}/cloudwatch-agent/config"
  description = "CloudWatch Agent configuration for Apex Inventory EC2 nodes"
  type        = "String"
  value = jsonencode({
    agent = {
      metrics_collection_interval = 60
      run_as_user                 = "cwagent"
    }
    metrics = {
      namespace = "CWAgent"
      append_dimensions = {
        InstanceId = "$${aws:InstanceId}"
      }
      metrics_collected = {
        mem = {
          measurement                 = ["mem_used_percent"]
          metrics_collection_interval = 60
        }
        disk = {
          measurement                 = ["used_percent"]
          metrics_collection_interval = 60
          resources                   = ["/"]
        }
      }
    }
    logs = {
      logs_collected = {
        files = {
          collect_list = [
            {
              file_path       = "/var/log/syslog"
              log_group_name  = aws_cloudwatch_log_group.ec2_syslog.name
              log_stream_name = "{instance_id}/syslog"
            },
            {
              file_path       = "/var/log/auth.log"
              log_group_name  = aws_cloudwatch_log_group.ec2_auth.name
              log_stream_name = "{instance_id}/auth"
            }
          ]
        }
      }
    }
  })

  tags = { Name = "${var.name_prefix}-cwagent-config" }
}

# ------------------------------------------------------------------------------
# EC2 CPU & Status Check Alarms
# ------------------------------------------------------------------------------

resource "aws_cloudwatch_metric_alarm" "cp_cpu" {
  count = var.enable_alarms ? length(var.control_plane_instance_ids) : 0

  alarm_name          = "${var.name_prefix}-cp-${count.index + 1}-high-cpu"
  alarm_description   = "Control Plane ${count.index + 1} CPU > 80%"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "CPUUtilization"
  namespace           = "AWS/EC2"
  period              = 300
  statistic           = "Average"
  threshold           = 80
  alarm_actions       = [aws_sns_topic.alarms[0].arn]
  ok_actions          = [aws_sns_topic.alarms[0].arn]

  dimensions = {
    InstanceId = var.control_plane_instance_ids[count.index]
  }
}

resource "aws_cloudwatch_metric_alarm" "cp_status" {
  count = var.enable_alarms ? length(var.control_plane_instance_ids) : 0

  alarm_name          = "${var.name_prefix}-cp-${count.index + 1}-status-check"
  alarm_description   = "Control Plane ${count.index + 1} status check failed"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "StatusCheckFailed"
  namespace           = "AWS/EC2"
  period              = 60
  statistic           = "Maximum"
  threshold           = 0
  alarm_actions       = [aws_sns_topic.alarms[0].arn]
  ok_actions          = [aws_sns_topic.alarms[0].arn]

  dimensions = {
    InstanceId = var.control_plane_instance_ids[count.index]
  }
}

resource "aws_cloudwatch_metric_alarm" "worker_cpu" {
  count = var.enable_alarms ? length(var.worker_instance_ids) : 0

  alarm_name          = "${var.name_prefix}-worker-${count.index + 1}-high-cpu"
  alarm_description   = "Worker ${count.index + 1} CPU > 80%"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "CPUUtilization"
  namespace           = "AWS/EC2"
  period              = 300
  statistic           = "Average"
  threshold           = 80
  alarm_actions       = [aws_sns_topic.alarms[0].arn]
  ok_actions          = [aws_sns_topic.alarms[0].arn]

  dimensions = {
    InstanceId = var.worker_instance_ids[count.index]
  }
}

resource "aws_cloudwatch_metric_alarm" "worker_status" {
  count = var.enable_alarms ? length(var.worker_instance_ids) : 0

  alarm_name          = "${var.name_prefix}-worker-${count.index + 1}-status-check"
  alarm_description   = "Worker ${count.index + 1} status check failed"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "StatusCheckFailed"
  namespace           = "AWS/EC2"
  period              = 60
  statistic           = "Maximum"
  threshold           = 0
  alarm_actions       = [aws_sns_topic.alarms[0].arn]
  ok_actions          = [aws_sns_topic.alarms[0].arn]

  dimensions = {
    InstanceId = var.worker_instance_ids[count.index]
  }
}

# ------------------------------------------------------------------------------
# RDS Alarms
# ------------------------------------------------------------------------------

resource "aws_cloudwatch_metric_alarm" "rds_cpu" {
  count = var.enable_alarms ? 1 : 0

  alarm_name          = "${var.name_prefix}-rds-high-cpu"
  alarm_description   = "RDS PostgreSQL CPU > 80%"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "CPUUtilization"
  namespace           = "AWS/RDS"
  period              = 300
  statistic           = "Average"
  threshold           = 80
  alarm_actions       = [aws_sns_topic.alarms[0].arn]
  ok_actions          = [aws_sns_topic.alarms[0].arn]

  dimensions = {
    DBInstanceIdentifier = var.rds_instance_id
  }
}

resource "aws_cloudwatch_metric_alarm" "rds_storage" {
  count = var.enable_alarms ? 1 : 0

  alarm_name          = "${var.name_prefix}-rds-low-storage"
  alarm_description   = "RDS free storage < 2 GB"
  comparison_operator = "LessThanThreshold"
  evaluation_periods  = 2
  metric_name         = "FreeStorageSpace"
  namespace           = "AWS/RDS"
  period              = 300
  statistic           = "Average"
  threshold           = 2147483648
  alarm_actions       = [aws_sns_topic.alarms[0].arn]
  ok_actions          = [aws_sns_topic.alarms[0].arn]

  dimensions = {
    DBInstanceIdentifier = var.rds_instance_id
  }
}

resource "aws_cloudwatch_metric_alarm" "rds_connections" {
  count = var.enable_alarms ? 1 : 0

  alarm_name          = "${var.name_prefix}-rds-high-connections"
  alarm_description   = "RDS connections > ${var.rds_max_connections_threshold}"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "DatabaseConnections"
  namespace           = "AWS/RDS"
  period              = 300
  statistic           = "Average"
  threshold           = var.rds_max_connections_threshold
  alarm_actions       = [aws_sns_topic.alarms[0].arn]
  ok_actions          = [aws_sns_topic.alarms[0].arn]

  dimensions = {
    DBInstanceIdentifier = var.rds_instance_id
  }
}
