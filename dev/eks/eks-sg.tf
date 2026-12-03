# Control plane
resource "aws_security_group" "eks_cluster_sg" {
  name_prefix = "${var.eks_cluster_name}-sg"
  vpc_id      = var.vpc_id
  description = "Security group for EKS control plane"

  tags = merge(var.tags, { Name = "${var.eks_cluster_name}-sg" })
}

resource "aws_security_group_rule" "cluster_ingress_nodes" {
  type                     = "ingress"
  from_port                = 443
  to_port                  = 443
  protocol                 = "tcp"
  source_security_group_id = aws_security_group.eks_nodes_sg.id
  security_group_id        = aws_security_group.eks_cluster_sg.id
  description              = "Kubernetes API from nodes"
}

resource "aws_security_group_rule" "cluster_ingress_runner" {
  type                     = "ingress"
  from_port                = 443
  to_port                  = 443
  protocol                 = "tcp"
  source_security_group_id = var.runner_security_group_id
  security_group_id        = aws_security_group.eks_cluster_sg.id
  description              = "Kubernetes API from the ecom runner"
}

resource "aws_security_group_rule" "runner_egress_cluster" {
  type                     = "egress"
  from_port                = 443
  to_port                  = 443
  protocol                 = "tcp"
  source_security_group_id = aws_security_group.eks_cluster_sg.id
  security_group_id        = var.runner_security_group_id
  description              = "Runner to the Kubernetes API"
}

# Worker nodes
resource "aws_security_group" "eks_nodes_sg" {
  name_prefix = "${var.eks_cluster_name}-nodes-sg"
  vpc_id      = var.vpc_id
  description = "Security group for EKS worker nodes"

  tags = merge(var.tags, { Name = "${var.eks_cluster_name}-nodes-sg" })
}

resource "aws_security_group_rule" "nodes_ingress_cluster" {
  type                     = "ingress"
  from_port                = 1025
  to_port                  = 65535
  protocol                 = "tcp"
  source_security_group_id = aws_security_group.eks_cluster_sg.id
  security_group_id        = aws_security_group.eks_nodes_sg.id
  description              = "Control plane to kubelet and webhooks"
}

# Pod to pod across nodes (Istio mTLS, Kafka, Cassandra, ...)
resource "aws_security_group_rule" "nodes_ingress_nodes" {
  type              = "ingress"
  from_port         = 0
  to_port           = 0
  protocol          = "-1"
  self              = true
  security_group_id = aws_security_group.eks_nodes_sg.id
  description       = "Node to node"
}

resource "aws_security_group_rule" "nodes_egress_nodes" {
  type              = "egress"
  from_port         = 0
  to_port           = 0
  protocol          = "-1"
  self              = true
  security_group_id = aws_security_group.eks_nodes_sg.id
  description       = "Node to node"
}

resource "aws_security_group_rule" "nodes_ingress_runner" {
  type                     = "ingress"
  from_port                = 443
  to_port                  = 443
  protocol                 = "tcp"
  source_security_group_id = var.runner_security_group_id
  security_group_id        = aws_security_group.eks_nodes_sg.id
  description              = "Runner to node webhooks"
}

resource "aws_security_group_rule" "runner_egress_nodes" {
  type                     = "egress"
  from_port                = 443
  to_port                  = 443
  protocol                 = "tcp"
  source_security_group_id = aws_security_group.eks_nodes_sg.id
  security_group_id        = var.runner_security_group_id
  description              = "Runner to node webhooks"
}

resource "aws_security_group_rule" "nodes_egress_cluster" {
  type                     = "egress"
  from_port                = 443
  to_port                  = 443
  protocol                 = "tcp"
  source_security_group_id = aws_security_group.eks_cluster_sg.id
  security_group_id        = aws_security_group.eks_nodes_sg.id
  description              = "Nodes to the Kubernetes API"
}

# Interface endpoints sit in the private subnets
resource "aws_security_group_rule" "nodes_egress_vpce" {
  type              = "egress"
  from_port         = 443
  to_port           = 443
  protocol          = "tcp"
  cidr_blocks       = var.private_subnet_cidrs
  security_group_id = aws_security_group.eks_nodes_sg.id
  description       = "VPC endpoints"
}

resource "aws_security_group_rule" "nodes_egress_s3" {
  type              = "egress"
  from_port         = 443
  to_port           = 443
  protocol          = "tcp"
  prefix_list_ids   = [aws_vpc_endpoint.s3.prefix_list_id]
  security_group_id = aws_security_group.eks_nodes_sg.id
  description       = "S3 through the gateway endpoint"
}

resource "aws_security_group_rule" "nodes_egress_ntp" {
  type              = "egress"
  from_port         = 123
  to_port           = 123
  protocol          = "udp"
  cidr_blocks       = ["169.254.169.123/32"]
  security_group_id = aws_security_group.eks_nodes_sg.id
  description       = "Amazon Time Sync"
}

resource "aws_security_group_rule" "nodes_egress_dns_udp" {
  type              = "egress"
  from_port         = 53
  to_port           = 53
  protocol          = "udp"
  cidr_blocks       = [var.vpc_cidr]
  security_group_id = aws_security_group.eks_nodes_sg.id
  description       = "DNS inside the VPC"
}

resource "aws_security_group_rule" "nodes_egress_dns_tcp" {
  type              = "egress"
  from_port         = 53
  to_port           = 53
  protocol          = "tcp"
  cidr_blocks       = [var.vpc_cidr]
  security_group_id = aws_security_group.eks_nodes_sg.id
  description       = "DNS inside the VPC (large answers)"
}
