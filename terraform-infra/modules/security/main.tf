# ==============================================================================
# Security Groups - Apex Inventory Production
# ==============================================================================

data "aws_ec2_managed_prefix_list" "cloudfront" {
  name = "com.amazonaws.global.cloudfront.origin-facing"
}

# ------------------------------------------------------------------------------
# 1. ALB Security Group (Restricted to CloudFront Origin-Facing Prefix List)
# ------------------------------------------------------------------------------

resource "aws_security_group" "alb" {
  name        = "${var.name_prefix}-alb-sg"
  description = "Security group for the Application Load Balancer"
  vpc_id      = var.vpc_id

  tags = { Name = "${var.name_prefix}-alb-sg" }
}

resource "aws_vpc_security_group_ingress_rule" "alb_https_cloudfront" {
  security_group_id = aws_security_group.alb.id
  prefix_list_id    = data.aws_ec2_managed_prefix_list.cloudfront.id
  from_port         = 443
  to_port           = 443
  ip_protocol       = "tcp"
  description       = "HTTPS from CloudFront origin-facing servers only"
  tags              = { Name = "${var.name_prefix}-alb-https-cf" }
}

resource "aws_vpc_security_group_ingress_rule" "alb_http_cloudfront" {
  count = var.enable_http_listener ? 1 : 0

  security_group_id = aws_security_group.alb.id
  prefix_list_id    = data.aws_ec2_managed_prefix_list.cloudfront.id
  from_port         = 80
  to_port           = 80
  ip_protocol       = "tcp"
  description       = "HTTP from CloudFront origin-facing servers only"
  tags              = { Name = "${var.name_prefix}-alb-http-cf" }
}

resource "aws_vpc_security_group_egress_rule" "alb_to_workers" {
  security_group_id            = aws_security_group.alb.id
  referenced_security_group_id = aws_security_group.worker.id
  from_port                    = var.nodeport
  to_port                      = var.nodeport
  ip_protocol                  = "tcp"
  description                  = "NodePort to K3s workers"
  tags                         = { Name = "${var.name_prefix}-alb-to-workers" }
}

# ------------------------------------------------------------------------------
# 2. Bastion Security Group
# ------------------------------------------------------------------------------

resource "aws_security_group" "bastion" {
  name        = "${var.name_prefix}-bastion-sg"
  description = "Security group for the Bastion host"
  vpc_id      = var.vpc_id

  tags = { Name = "${var.name_prefix}-bastion-sg" }
}

resource "aws_vpc_security_group_ingress_rule" "bastion_ssh" {
  count = var.admin_cidr != "" ? 1 : 0

  security_group_id = aws_security_group.bastion.id
  cidr_ipv4         = var.admin_cidr
  from_port         = 22
  to_port           = 22
  ip_protocol       = "tcp"
  description       = "SSH from trusted admin CIDR"
  tags              = { Name = "${var.name_prefix}-bastion-ssh" }
}

resource "aws_vpc_security_group_egress_rule" "bastion_all_outbound" {
  security_group_id = aws_security_group.bastion.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
  description       = "All outbound for administration"
  tags              = { Name = "${var.name_prefix}-bastion-egress-all" }
}

# ------------------------------------------------------------------------------
# 3. Control Plane Security Group
# ------------------------------------------------------------------------------

resource "aws_security_group" "control_plane" {
  name        = "${var.name_prefix}-control-plane-sg"
  description = "Security group for K3s Control Plane nodes"
  vpc_id      = var.vpc_id

  tags = { Name = "${var.name_prefix}-control-plane-sg" }
}

resource "aws_vpc_security_group_ingress_rule" "cp_api_from_bastion" {
  security_group_id            = aws_security_group.control_plane.id
  referenced_security_group_id = aws_security_group.bastion.id
  from_port                    = 6443
  to_port                      = 6443
  ip_protocol                  = "tcp"
  description                  = "K8s API from bastion"
  tags                         = { Name = "${var.name_prefix}-cp-api-bastion" }
}

resource "aws_vpc_security_group_ingress_rule" "cp_api_from_workers" {
  security_group_id            = aws_security_group.control_plane.id
  referenced_security_group_id = aws_security_group.worker.id
  from_port                    = 6443
  to_port                      = 6443
  ip_protocol                  = "tcp"
  description                  = "K8s API from workers"
  tags                         = { Name = "${var.name_prefix}-cp-api-workers" }
}

resource "aws_vpc_security_group_ingress_rule" "cp_api_self" {
  security_group_id            = aws_security_group.control_plane.id
  referenced_security_group_id = aws_security_group.control_plane.id
  from_port                    = 6443
  to_port                      = 6443
  ip_protocol                  = "tcp"
  description                  = "K8s API between control plane nodes"
  tags                         = { Name = "${var.name_prefix}-cp-api-self" }
}

resource "aws_vpc_security_group_ingress_rule" "cp_api_nlb_healthcheck" {
  count = length(var.private_app_subnet_cidrs)

  security_group_id = aws_security_group.control_plane.id
  cidr_ipv4         = var.private_app_subnet_cidrs[count.index]
  from_port         = 6443
  to_port           = 6443
  ip_protocol       = "tcp"
  description       = "Internal NLB health checks and traffic from private app subnets"
  tags              = { Name = "${var.name_prefix}-cp-api-nlb-${count.index + 1}" }
}

resource "aws_vpc_security_group_ingress_rule" "cp_etcd" {
  security_group_id            = aws_security_group.control_plane.id
  referenced_security_group_id = aws_security_group.control_plane.id
  from_port                    = 2379
  to_port                      = 2380
  ip_protocol                  = "tcp"
  description                  = "etcd cluster communication"
  tags                         = { Name = "${var.name_prefix}-cp-etcd" }
}

resource "aws_vpc_security_group_ingress_rule" "cp_kubelet_self" {
  security_group_id            = aws_security_group.control_plane.id
  referenced_security_group_id = aws_security_group.control_plane.id
  from_port                    = 10250
  to_port                      = 10250
  ip_protocol                  = "tcp"
  description                  = "Kubelet API from control planes"
  tags                         = { Name = "${var.name_prefix}-cp-kubelet-self" }
}

resource "aws_vpc_security_group_ingress_rule" "cp_vxlan_self" {
  security_group_id            = aws_security_group.control_plane.id
  referenced_security_group_id = aws_security_group.control_plane.id
  from_port                    = 8472
  to_port                      = 8472
  ip_protocol                  = "udp"
  description                  = "VXLAN overlay between control planes"
  tags                         = { Name = "${var.name_prefix}-cp-vxlan-self" }
}

resource "aws_vpc_security_group_ingress_rule" "cp_vxlan_workers" {
  security_group_id            = aws_security_group.control_plane.id
  referenced_security_group_id = aws_security_group.worker.id
  from_port                    = 8472
  to_port                      = 8472
  ip_protocol                  = "udp"
  description                  = "VXLAN overlay from workers"
  tags                         = { Name = "${var.name_prefix}-cp-vxlan-workers" }
}

resource "aws_vpc_security_group_ingress_rule" "cp_node_exporter" {
  security_group_id = aws_security_group.control_plane.id
  cidr_ipv4         = var.vpc_cidr
  from_port         = 9100
  to_port           = 9100
  ip_protocol       = "tcp"
  description       = "Node Exporter - internal VPC"
  tags              = { Name = "${var.name_prefix}-cp-node-exporter" }
}

resource "aws_vpc_security_group_egress_rule" "cp_all_outbound" {
  security_group_id = aws_security_group.control_plane.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
  description       = "All outbound traffic"
  tags              = { Name = "${var.name_prefix}-cp-egress-all" }
}

# ------------------------------------------------------------------------------
# 4. Worker Security Group
# ------------------------------------------------------------------------------

resource "aws_security_group" "worker" {
  name        = "${var.name_prefix}-worker-sg"
  description = "Security group for K3s Worker nodes"
  vpc_id      = var.vpc_id

  tags = { Name = "${var.name_prefix}-worker-sg" }
}

resource "aws_vpc_security_group_ingress_rule" "worker_nodeport_alb" {
  security_group_id            = aws_security_group.worker.id
  referenced_security_group_id = aws_security_group.alb.id
  from_port                    = var.nodeport
  to_port                      = var.nodeport
  ip_protocol                  = "tcp"
  description                  = "NodePort from ALB only"
  tags                         = { Name = "${var.name_prefix}-worker-nodeport-alb" }
}

resource "aws_vpc_security_group_ingress_rule" "worker_kubelet_cp" {
  security_group_id            = aws_security_group.worker.id
  referenced_security_group_id = aws_security_group.control_plane.id
  from_port                    = 10250
  to_port                      = 10250
  ip_protocol                  = "tcp"
  description                  = "Kubelet API from control planes"
  tags                         = { Name = "${var.name_prefix}-worker-kubelet-cp" }
}

resource "aws_vpc_security_group_ingress_rule" "worker_vxlan_self" {
  security_group_id            = aws_security_group.worker.id
  referenced_security_group_id = aws_security_group.worker.id
  from_port                    = 8472
  to_port                      = 8472
  ip_protocol                  = "udp"
  description                  = "VXLAN overlay between workers"
  tags                         = { Name = "${var.name_prefix}-worker-vxlan-self" }
}

resource "aws_vpc_security_group_ingress_rule" "worker_vxlan_cp" {
  security_group_id            = aws_security_group.worker.id
  referenced_security_group_id = aws_security_group.control_plane.id
  from_port                    = 8472
  to_port                      = 8472
  ip_protocol                  = "udp"
  description                  = "VXLAN overlay from control planes"
  tags                         = { Name = "${var.name_prefix}-worker-vxlan-cp" }
}

resource "aws_vpc_security_group_ingress_rule" "worker_node_exporter" {
  security_group_id = aws_security_group.worker.id
  cidr_ipv4         = var.vpc_cidr
  from_port         = 9100
  to_port           = 9100
  ip_protocol       = "tcp"
  description       = "Node Exporter - internal VPC"
  tags              = { Name = "${var.name_prefix}-worker-node-exporter" }
}

resource "aws_vpc_security_group_egress_rule" "worker_all_outbound" {
  security_group_id = aws_security_group.worker.id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
  description       = "All outbound traffic"
  tags              = { Name = "${var.name_prefix}-worker-egress-all" }
}

# ------------------------------------------------------------------------------
# 5. Lambda Security Group
# ------------------------------------------------------------------------------

resource "aws_security_group" "lambda" {
  name        = "${var.name_prefix}-lambda-sg"
  description = "Security group for Notification Lambda function"
  vpc_id      = var.vpc_id

  tags = { Name = "${var.name_prefix}-lambda-sg" }
}

resource "aws_vpc_security_group_egress_rule" "lambda_to_rds" {
  security_group_id            = aws_security_group.lambda.id
  referenced_security_group_id = aws_security_group.rds.id
  from_port                    = 5432
  to_port                      = 5432
  ip_protocol                  = "tcp"
  description                  = "PostgreSQL to RDS"
  tags                         = { Name = "${var.name_prefix}-lambda-to-rds" }
}

resource "aws_vpc_security_group_egress_rule" "lambda_https" {
  security_group_id = aws_security_group.lambda.id
  cidr_ipv4         = var.vpc_cidr
  from_port         = 443
  to_port           = 443
  ip_protocol       = "tcp"
  description       = "HTTPS to VPC endpoints"
  tags              = { Name = "${var.name_prefix}-lambda-https" }
}

# ------------------------------------------------------------------------------
# 6. RDS Security Group
# ------------------------------------------------------------------------------

resource "aws_security_group" "rds" {
  name        = "${var.name_prefix}-rds-sg"
  description = "Security group for RDS PostgreSQL"
  vpc_id      = var.vpc_id

  tags = { Name = "${var.name_prefix}-rds-sg" }
}

resource "aws_vpc_security_group_ingress_rule" "rds_from_workers" {
  security_group_id            = aws_security_group.rds.id
  referenced_security_group_id = aws_security_group.worker.id
  from_port                    = 5432
  to_port                      = 5432
  ip_protocol                  = "tcp"
  description                  = "PostgreSQL from K3s workers"
  tags                         = { Name = "${var.name_prefix}-rds-from-workers" }
}

resource "aws_vpc_security_group_ingress_rule" "rds_from_lambda" {
  security_group_id            = aws_security_group.rds.id
  referenced_security_group_id = aws_security_group.lambda.id
  from_port                    = 5432
  to_port                      = 5432
  ip_protocol                  = "tcp"
  description                  = "PostgreSQL from Lambda"
  tags                         = { Name = "${var.name_prefix}-rds-from-lambda" }
}

resource "aws_vpc_security_group_ingress_rule" "rds_from_bastion" {
  security_group_id            = aws_security_group.rds.id
  referenced_security_group_id = aws_security_group.bastion.id
  from_port                    = 5432
  to_port                      = 5432
  ip_protocol                  = "tcp"
  description                  = "PostgreSQL from bastion for administration"
  tags                         = { Name = "${var.name_prefix}-rds-from-bastion" }
}
