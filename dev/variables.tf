variable "aws_region" {
  type = string
}

variable "environment" {
  type = string
}

variable "state_bucket_name" {
  type        = string
  description = "S3 bucket that holds the Terraform state (also read for the init_aws outputs)"
}

variable "eks_cluster_name" {
  type = string
}

variable "eks_version" {
  type        = string
  description = "Kubernetes version of the control plane"
}

variable "eks_addon_coredns" {
  type = string
}

variable "eks_addon_kube_proxy" {
  type = string
}

variable "eks_addon_vpc_cni" {
  type = string
}

variable "eks_addon_ebs_csi_driver" {
  type = string
}

variable "eks_addon_secrets_store_csi" {
  type = string
}

variable "lt_desired_size" {
  type = number
}

variable "lt_max_size" {
  type = number
}

variable "lt_min_size" {
  type = number
}

variable "lt_instance_types" {
  type = list(string)
}

variable "lt_disk_size" {
  type = number
}

variable "lt_key_name" {
  type    = string
  default = null
}

variable "karpenter_version" {
  type        = string
  description = "Karpenter Helm chart version (exact). 1.9 or later is needed for Kubernetes 1.35"
}

variable "karpenter_image_tag" {
  type        = string
  description = "Karpenter controller image tag mirrored into private ECR (mirror/images.json); keep equal to the chart version"
}

variable "karpenter_general_capacity_types" {
  type = list(string)
}

variable "karpenter_general_instance_types" {
  type = list(string)
}

variable "karpenter_general_cpu_limit" {
  type = number
}

variable "karpenter_stable_capacity_types" {
  type = list(string)
}

variable "karpenter_stable_instance_types" {
  type = list(string)
}

variable "karpenter_stable_cpu_limit" {
  type = number
}

variable "karpenter_consolidate_after" {
  type = string
}

variable "karpenter_node_volume_size" {
  type = number
}

variable "lbc_chart_version" {
  type        = string
  description = "aws-load-balancer-controller Helm chart version (exact)"
}

variable "lbc_image_tag" {
  type        = string
  description = "Controller image tag mirrored into private ECR (mirror/images.json)"
}
