# ==============================================================================
# Application Load Balancer - Apex Inventory
# ==============================================================================

resource "aws_lb" "main" {
  name               = "${var.name_prefix}-alb"
  internal           = false
  load_balancer_type = "application"
  security_groups    = [var.alb_sg_id]
  subnets            = var.public_subnet_ids

  enable_deletion_protection = var.enable_deletion_protection

  tags = {
    Name = "${var.name_prefix}-alb"
  }
}

# ------------------------------------------------------------------------------
# HTTPS Listener (443) - Required in production; rejects requests without
# matching X-Origin-Verify header from CloudFront.
# ------------------------------------------------------------------------------

resource "aws_lb_listener" "https" {
  count = var.environment == "production" || var.acm_certificate_arn != "" ? 1 : 0

  load_balancer_arn = aws_lb.main.arn
  port              = 443
  protocol          = "HTTPS"
  ssl_policy        = "ELBSecurityPolicy-TLS13-1-2-2021-06"
  certificate_arn   = var.acm_certificate_arn

  default_action {
    type = "fixed-response"
    fixed_response {
      content_type = "text/plain"
      message_body = "Forbidden: Direct ALB access is not permitted."
      status_code  = "403"
    }
  }

  lifecycle {
    precondition {
      condition     = var.acm_certificate_arn != ""
      error_message = "Production ALB HTTPS listener requires a valid acm_certificate_arn matching alb_origin_domain."
    }
  }
}

resource "aws_lb_listener_rule" "https_cloudfront_verify" {
  count = var.environment == "production" || var.acm_certificate_arn != "" ? 1 : 0

  listener_arn = aws_lb_listener.https[0].arn
  priority     = 10

  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.k3s.arn
  }

  condition {
    http_header {
      http_header_name = "X-Origin-Verify"
      values           = [var.origin_verify_secret]
    }
  }
}

# ------------------------------------------------------------------------------
# HTTP Listener (80) - Redirects to HTTPS when enabled; non-prod HTTP-only
# fallback requires explicit non-production environment.
# ------------------------------------------------------------------------------

resource "aws_lb_listener" "http" {
  count = var.enable_http_listener ? 1 : 0

  load_balancer_arn = aws_lb.main.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type = var.acm_certificate_arn != "" ? "redirect" : "fixed-response"

    dynamic "redirect" {
      for_each = var.acm_certificate_arn != "" ? [1] : []
      content {
        port        = "443"
        protocol    = "HTTPS"
        status_code = "HTTP_301"
      }
    }

    dynamic "fixed_response" {
      for_each = var.acm_certificate_arn == "" ? [1] : []
      content {
        content_type = "text/plain"
        message_body = "Forbidden: Direct ALB access is not permitted."
        status_code  = "403"
      }
    }
  }
}

resource "aws_lb_listener_rule" "http_cloudfront_verify" {
  count = var.enable_http_listener && var.acm_certificate_arn == "" && var.environment != "production" ? 1 : 0

  listener_arn = aws_lb_listener.http[0].arn
  priority     = 10

  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.k3s.arn
  }

  condition {
    http_header {
      http_header_name = "X-Origin-Verify"
      values           = [var.origin_verify_secret]
    }
  }
}

# ------------------------------------------------------------------------------
# Target Group - K3s Workers NodePort (ingress-nginx)
# ------------------------------------------------------------------------------

resource "aws_lb_target_group" "k3s" {
  name     = "${var.name_prefix}-k3s-tg"
  port     = var.nodeport
  protocol = "HTTP"
  vpc_id   = var.vpc_id

  health_check {
    enabled             = true
    healthy_threshold   = 2
    unhealthy_threshold = 3
    timeout             = 5
    interval            = 30
    path                = var.health_check_path
    port                = tostring(var.nodeport)
    protocol            = "HTTP"
    matcher             = "200"
  }

  tags = {
    Name = "${var.name_prefix}-k3s-tg"
  }
}

# ------------------------------------------------------------------------------
# Target Group Attachments - Worker Instances
# ------------------------------------------------------------------------------

resource "aws_lb_target_group_attachment" "workers" {
  count = length(var.worker_instance_ids)

  target_group_arn = aws_lb_target_group.k3s.arn
  target_id        = var.worker_instance_ids[count.index]
  port             = var.nodeport
}
