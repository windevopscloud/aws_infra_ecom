data "aws_route_tables" "private" {
  vpc_id = var.vpc_id

  filter {
    name   = "tag:Name"
    values = ["ecom-private-rt-*"]
  }
}

data "aws_iam_role" "runner" {
  name = var.runner_role_name
}

data "aws_caller_identity" "current" {}
