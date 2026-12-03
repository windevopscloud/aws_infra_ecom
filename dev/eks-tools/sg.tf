resource "aws_security_group" "tools" {
  name_prefix = "${var.cluster_name}-tools-sg"
  vpc_id      = var.vpc_id
  description = "Security group for the ecom EKS tools EC2"

  tags = merge(var.tags, { Name = "${var.cluster_name}-tools-sg" })
}

resource "aws_security_group_rule" "cluster_ingress_tools" {
  type                     = "ingress"
  from_port                = 443
  to_port                  = 443
  protocol                 = "tcp"
  source_security_group_id = aws_security_group.tools.id
  security_group_id        = var.cluster_security_group_id
  description              = "Kubernetes API access from the tools EC2"
}

resource "aws_security_group_rule" "tools_egress_cluster" {
  type                     = "egress"
  from_port                = 443
  to_port                  = 443
  protocol                 = "tcp"
  source_security_group_id = var.cluster_security_group_id
  security_group_id        = aws_security_group.tools.id
  description              = "Tools EC2 to the Kubernetes API"
}

resource "aws_security_group_rule" "tools_egress_vpce" {
  type              = "egress"
  from_port         = 443
  to_port           = 443
  protocol          = "tcp"
  cidr_blocks       = var.private_subnet_cidrs
  security_group_id = aws_security_group.tools.id
  description       = "VPC interface endpoints (SSM, STS, EKS, ECR...)"
}

resource "aws_security_group_rule" "tools_egress_s3" {
  type              = "egress"
  from_port         = 443
  to_port           = 443
  protocol          = "tcp"
  prefix_list_ids   = [var.s3_prefix_list_id]
  security_group_id = aws_security_group.tools.id
  description       = "S3 gateway endpoint (deploy bundles)"
}
