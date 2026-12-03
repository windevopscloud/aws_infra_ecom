data "aws_caller_identity" "current" {}

# Custom tools AMI (kubectl, helm, eksctl, psql, docker...) built by the build-ami job of the ecom-infra workflow
# from ./packer. Same rule as infra_aws: the job builds it when the packer folder changed or no AMI exists yet.
data "aws_ami" "tools" {
  most_recent = true
  owners      = ["self"]

  filter {
    name   = "name"
    values = ["ecom-eks-tools-ami-*"]
  }

  filter {
    name   = "state"
    values = ["available"]
  }
}

data "aws_iam_role" "runner" {
  name = var.runner_role_name
}
