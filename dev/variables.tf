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
