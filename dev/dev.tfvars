state_bucket_name = "windevopscloud-terraform-bucket"
aws_region        = "us-east-1"
environment       = "dev"

# EKS (n-2 on purpose, to practise the 1.35 -> 1.36 -> 1.37 upgrade)
eks_cluster_name            = "ecom-eks-cluster"
eks_version                 = "1.35"
eks_addon_coredns           = "v1.14.7-eksbuild.35"
eks_addon_kube_proxy        = "v1.35.3-eksbuild.69"
eks_addon_vpc_cni           = "v1.23.3-eksbuild.2"
eks_addon_ebs_csi_driver    = "v1.69.0-eksbuild.1"
eks_addon_secrets_store_csi = "v3.2.0-eksbuild.1"

# system node group (Karpenter adds the rest later)
lt_desired_size   = 3
lt_max_size       = 3
lt_min_size       = 3
lt_instance_types = ["m5.large"]
lt_disk_size      = 50
lt_key_name       = null

# Karpenter (nodes beyond the 3 system nodes)
karpenter_version   = "1.14.0"
karpenter_image_tag = "1.14.0"
# Sandbox limits: only t3/t3a up to medium, m4.large, m5.large; max 9 instances in the account (6 already used:
# 2 runners, tools box, 3 system nodes). cpu limits below allow at most 3 extra m5.large-size nodes.
karpenter_general_capacity_types = ["spot", "on-demand"] # set ["on-demand"] if the sandbox refuses spot
karpenter_general_instance_types = ["m5.large", "m4.large", "t3.medium", "t3a.medium"]
karpenter_general_cpu_limit      = 4
karpenter_stable_capacity_types  = ["on-demand"] # keep on-demand: stateful workloads
karpenter_stable_instance_types  = ["m5.large", "m4.large"]
karpenter_stable_cpu_limit       = 2
karpenter_consolidate_after      = "5m"
karpenter_node_volume_size       = 20

# AWS Load Balancer Controller (image tag must match mirror/images.json)
lbc_chart_version = "1.14.0"
lbc_image_tag     = "v2.14.1"
