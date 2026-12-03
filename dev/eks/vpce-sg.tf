resource "aws_security_group" "vpc_endpoint_eks_sg" {
  name_prefix = "ecom-vpce-sg-eks"
  vpc_id      = var.vpc_id
  description = "Security group for the EKS interface endpoints"

  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = var.private_subnet_cidrs
  }

  tags = merge(var.tags, { Name = "ecom-vpc-endpoint-sg-eks" })
}
