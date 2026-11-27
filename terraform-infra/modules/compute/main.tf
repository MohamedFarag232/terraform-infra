# ==============================================================================
# Compute Module - K3s Control Plane, Workers, and Internal API NLB
# ==============================================================================

data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"] # Canonical

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

# ------------------------------------------------------------------------------
# K3s Control Plane Instances (3 nodes for HA with embedded etcd)
# ------------------------------------------------------------------------------

resource "aws_instance" "control_plane" {
  count = var.control_plane_count

  ami                    = data.aws_ami.ubuntu.id
  instance_type          = var.control_plane_instance_type
  subnet_id              = element(var.private_app_subnet_ids, count.index % length(var.private_app_subnet_ids))
  vpc_security_group_ids = [var.control_plane_sg_id]
  iam_instance_profile   = var.instance_profile_name
  key_name               = var.ssh_key_name != "" ? var.ssh_key_name : null

  root_block_device {
    volume_size           = var.control_plane_volume_size
    volume_type           = "gp3"
    encrypted             = true
    delete_on_termination = true
  }

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  user_data = base64encode(templatefile("${path.module}/templates/k3s-node.sh.tftpl", {
    role       = "server"
    node_index = count.index
    name       = "${var.name_prefix}-cp-${count.index + 1}"
  }))

  tags = {
    Name = "${var.name_prefix}-cp-${count.index + 1}"
    Role = "control-plane"
  }

  lifecycle {
    ignore_changes = [ami, user_data]
  }
}

# ------------------------------------------------------------------------------
# Internal Network Load Balancer for K3s Kubernetes API (TCP 6443)
# ------------------------------------------------------------------------------

resource "aws_lb" "k3s_api" {
  name                             = "${var.name_prefix}-k3s-api-nlb"
  internal                         = true
  load_balancer_type               = "network"
  subnets                          = var.private_app_subnet_ids
  enable_cross_zone_load_balancing = true

  tags = {
    Name = "${var.name_prefix}-k3s-api-nlb"
  }
}

resource "aws_lb_target_group" "k3s_api" {
  name     = "${var.name_prefix}-k3s-api-tg"
  port     = 6443
  protocol = "TCP"
  vpc_id   = var.vpc_id

  health_check {
    enabled             = true
    protocol            = "TCP"
    port                = "6443"
    healthy_threshold   = 2
    unhealthy_threshold = 2
    interval            = 10
  }

  tags = {
    Name = "${var.name_prefix}-k3s-api-tg"
  }
}

resource "aws_lb_listener" "k3s_api" {
  load_balancer_arn = aws_lb.k3s_api.arn
  port              = 6443
  protocol          = "TCP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.k3s_api.arn
  }
}

resource "aws_lb_target_group_attachment" "k3s_api" {
  count = var.control_plane_count

  target_group_arn = aws_lb_target_group.k3s_api.arn
  target_id        = aws_instance.control_plane[count.index].id
  port             = 6443
}

# ------------------------------------------------------------------------------
# K3s Worker Instances
# ------------------------------------------------------------------------------

resource "aws_instance" "worker" {
  count = var.worker_count

  ami                    = data.aws_ami.ubuntu.id
  instance_type          = var.worker_instance_type
  subnet_id              = element(var.private_app_subnet_ids, count.index % length(var.private_app_subnet_ids))
  vpc_security_group_ids = [var.worker_sg_id]
  iam_instance_profile   = var.instance_profile_name
  key_name               = var.ssh_key_name != "" ? var.ssh_key_name : null

  root_block_device {
    volume_size           = var.worker_volume_size
    volume_type           = "gp3"
    encrypted             = true
    delete_on_termination = true
  }

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  user_data = base64encode(templatefile("${path.module}/templates/k3s-node.sh.tftpl", {
    role       = "agent"
    node_index = count.index
    name       = "${var.name_prefix}-worker-${count.index + 1}"
  }))

  tags = {
    Name = "${var.name_prefix}-worker-${count.index + 1}"
    Role = "worker"
  }

  lifecycle {
    ignore_changes = [ami, user_data]
  }
}
