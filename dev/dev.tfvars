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
eks_addon_secrets_store_csi = "v3.2.0-eksbuild.1-csi-driver-provider"

# system node group (Karpenter adds the rest later)
lt_desired_size   = 3
lt_max_size       = 6
lt_min_size       = 3
lt_instance_types = ["m5.xlarge"]
lt_disk_size      = 50
lt_key_name       = null
