# Everything account level (VPC, subnets, runner, ECR) comes from the init_aws state
data "terraform_remote_state" "bootstrap" {
  backend = "s3"

  config = {
    bucket = var.state_bucket_name
    key    = "bootstrap/terraform.tfstate"
    region = var.aws_region
  }
}

data "aws_eks_cluster_auth" "this" {
  name = module.eks.cluster_name
}

locals {
  vpc_id               = data.terraform_remote_state.bootstrap.outputs.ecom_vpc_id
  vpc_cidr             = data.terraform_remote_state.bootstrap.outputs.ecom_vpc_cidr
  private_subnets      = data.terraform_remote_state.bootstrap.outputs.ecom_private_subnets
  private_subnet_cidrs = data.terraform_remote_state.bootstrap.outputs.ecom_private_subnets_cidr_blocks
  runner_sg_id         = data.terraform_remote_state.bootstrap.outputs.ecom_runner_security_group_id
  runner_role_name     = data.terraform_remote_state.bootstrap.outputs.ecom_runner_role_name
  ecr_repos            = data.terraform_remote_state.bootstrap.outputs.ecr_repository_names
}
