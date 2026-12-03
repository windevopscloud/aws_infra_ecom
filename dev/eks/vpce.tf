locals {
  interface_endpoints = toset([
    "ecr.api",
    "ecr.dkr",
    "logs",
    "sts",
    "eks",
    "ec2",
    "elasticloadbalancing",
    "secretsmanager",
    "sqs",
  ])
}

resource "aws_vpc_endpoint" "interface" {
  for_each = local.interface_endpoints

  vpc_id              = var.vpc_id
  service_name        = "com.amazonaws.${var.aws_region}.${each.value}"
  vpc_endpoint_type   = "Interface"
  private_dns_enabled = true
  subnet_ids          = var.private_subnets
  security_group_ids  = [aws_security_group.vpc_endpoint_eks_sg.id]

  tags = merge(var.tags, { Name = "ecom-${replace(each.value, ".", "-")}-vpc-endpoint" })
}

# S3 gateway endpoint (free)
resource "aws_vpc_endpoint" "s3" {
  vpc_id            = var.vpc_id
  service_name      = "com.amazonaws.${var.aws_region}.s3"
  vpc_endpoint_type = "Gateway"
  route_table_ids   = data.aws_route_tables.private.ids

  tags = merge(var.tags, { Name = "ecom-s3-vpc-endpoint" })
}
