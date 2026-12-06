variable "environment" {
  type = string
}

variable "aws_region" {
  type = string
}

variable "eks_cluster_name" {
  type = string
}

variable "eks_version" {
  type = string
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

variable "secrets_store_csi_sync_secret" {
  type        = bool
  description = "Allow SecretProviderClass objects to create Kubernetes Secrets"
}

variable "secrets_store_csi_rotation_enabled" {
  type        = bool
  description = "Refresh mounted secrets and synced Kubernetes Secrets after the source changes"
}

variable "secrets_store_csi_rotation_poll_interval" {
  type        = string
  description = "How often the driver checks for changes, for example 15s"
}

variable "vpc_id" {
  type = string
}

variable "vpc_cidr" {
  type = string
}

variable "private_subnets" {
  type = list(string)
}

variable "private_subnet_cidrs" {
  type = list(string)
}

variable "runner_security_group_id" {
  type        = string
  description = "Security group of the ecom runner EC2, allowed to reach the API server"
}

variable "runner_role_name" {
  type        = string
  description = "IAM role of the ecom runner EC2, gets cluster admin through an access entry"
}

variable "eks_addon_metrics_server" {
  type        = string
  description = "metrics-server add-on version; empty = the default version AWS picks for this Kubernetes version"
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

variable "tags" {
  type    = map(string)
  default = {}
}

variable "log_retention_days" {
  type        = number
  description = "Days the EKS control plane logs (api, audit, authenticator) stay in CloudWatch"
}

variable "imds_hop_limit" {
  type        = number
  description = "Hop limit of the instance metadata service on the managed nodes. 1 = pods cannot read the node's IAM credentials; 2 = they can"
}

variable "vpc_cni_network_policy" {
  type        = bool
  description = "Turn on Kubernetes NetworkPolicy enforcement in the VPC CNI add-on"
}
