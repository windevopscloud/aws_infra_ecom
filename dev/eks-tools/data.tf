data "aws_caller_identity" "current" {}

# Same pre-baked tools AMI (kubectl, helm, aws cli, istioctl...) that infra_aws uses; AMIs are per account
data "aws_ami" "tools" {
  most_recent = true
  owners      = ["self"]

  filter {
    name   = "name"
    values = ["eks-tools-ami-*"]
  }

  filter {
    name   = "state"
    values = ["available"]
  }
}

data "aws_iam_role" "runner" {
  name = var.runner_role_name
}
