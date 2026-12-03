# Include all modules

module "eks" {
  source = "./eks"

  environment                 = var.environment
  aws_region                  = var.aws_region
  eks_cluster_name            = var.eks_cluster_name
  eks_version                 = var.eks_version
  eks_addon_coredns           = var.eks_addon_coredns
  eks_addon_kube_proxy        = var.eks_addon_kube_proxy
  eks_addon_vpc_cni           = var.eks_addon_vpc_cni
  eks_addon_ebs_csi_driver    = var.eks_addon_ebs_csi_driver
  eks_addon_secrets_store_csi = var.eks_addon_secrets_store_csi
  vpc_id                      = local.vpc_id
  vpc_cidr                    = local.vpc_cidr
  private_subnets             = local.private_subnets
  private_subnet_cidrs        = local.private_subnet_cidrs
  runner_security_group_id    = local.runner_sg_id
  runner_role_name            = local.runner_role_name
  lt_desired_size             = var.lt_desired_size
  lt_max_size                 = var.lt_max_size
  lt_min_size                 = var.lt_min_size
  lt_instance_types           = var.lt_instance_types
  lt_disk_size                = var.lt_disk_size
  lt_key_name                 = var.lt_key_name

  tags = {
    Environment = "ecom-${var.environment}"
    Terraform   = "true"
  }
}

# In-VPC box that runs deploy scripts (same pattern as infra_aws: runner -> S3 bundle -> SSM -> apply.sh)
module "tools" {
  source = "./eks-tools"

  environment               = var.environment
  aws_region                = var.aws_region
  cluster_name              = module.eks.cluster_name
  cluster_security_group_id = module.eks.cluster_security_group_id
  s3_prefix_list_id         = module.eks.s3_prefix_list_id
  vpc_id                    = local.vpc_id
  private_subnets           = local.private_subnets
  private_subnet_cidrs      = local.private_subnet_cidrs
  runner_role_name          = local.runner_role_name

  tags = {
    Environment = "ecom-${var.environment}"
    Terraform   = "true"
  }
}

# Nodes beyond the 3 managed ones: general (spot first) and stable (on-demand, tainted) pools
module "karpenter" {
  source = "./karpenter"

  environment            = var.environment
  aws_region             = var.aws_region
  cluster_name           = module.eks.cluster_name
  cluster_endpoint       = module.eks.cluster_endpoint
  oidc_provider_arn      = module.eks.oidc_provider_arn
  oidc_provider_url      = module.eks.oidc_provider_url
  node_role_name         = module.eks.node_role_name
  node_role_arn          = module.eks.node_role_arn
  node_security_group_id = module.eks.node_security_group_id
  subnet_ids             = local.private_subnets

  karpenter_version      = var.karpenter_version
  karpenter_image_tag    = var.karpenter_image_tag
  general_capacity_types = var.karpenter_general_capacity_types
  general_instance_types = var.karpenter_general_instance_types
  general_cpu_limit      = var.karpenter_general_cpu_limit
  stable_capacity_types  = var.karpenter_stable_capacity_types
  stable_instance_types  = var.karpenter_stable_instance_types
  stable_cpu_limit       = var.karpenter_stable_cpu_limit
  consolidate_after      = var.karpenter_consolidate_after
  node_volume_size       = var.karpenter_node_volume_size

  tags = {
    Environment = "ecom-${var.environment}"
    Terraform   = "true"
  }

  # nodes must exist to host the controller; the karpenter image must already be mirrored into ECR
  depends_on = [module.eks]
}

# Creates AWS load balancers (NLB/ALB) from Service and Ingress objects
module "lbcontroller" {
  source = "./lbcontroller"

  environment        = var.environment
  aws_region         = var.aws_region
  cluster_name       = module.eks.cluster_name
  oidc_provider_arn  = module.eks.oidc_provider_arn
  oidc_provider_url  = module.eks.oidc_provider_url
  vpc_id             = local.vpc_id
  private_subnet_ids = local.private_subnets
  chart_version      = var.lbc_chart_version
  image_tag          = var.lbc_image_tag

  tags = {
    Environment = "ecom-${var.environment}"
    Terraform   = "true"
  }

  # nodes must exist to host the controller; its image must already be mirrored into ECR
  depends_on = [module.eks]
}
