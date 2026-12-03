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

# ---- Karpenter ----
variable "karpenter_namespace" {
  type = string
}

variable "karpenter_service_account_name" {
  type = string
}

variable "karpenter_chart_repository" {
  type = string
}

variable "karpenter_version" {
  type        = string
  description = "Karpenter Helm chart version (exact). 1.9 or later is needed for Kubernetes 1.35"
}

variable "karpenter_image_repository_name" {
  type = string
}

variable "karpenter_image_tag" {
  type        = string
  description = "Karpenter controller image tag mirrored into private ECR (mirror/images.json); keep equal to the chart version"
}

variable "karpenter_replicas" {
  type = number
}

variable "karpenter_controller_resources" {
  type = object({
    requests = map(string)
    limits   = map(string)
  })
}

variable "karpenter_isolated_vpc" {
  type = bool
}

variable "karpenter_helm_timeout" {
  type = number
}

variable "karpenter_interruption_queue_retention_seconds" {
  type = number
}

variable "karpenter_ami_alias" {
  type = string
}

variable "karpenter_node_volume_size" {
  type = number
}

variable "karpenter_nodepools" {
  type = map(object({
    capacity_types       = list(string)
    instance_types       = list(string)
    cpu_limit            = number
    consolidation_policy = string
    consolidate_after    = string
    expire_after         = string
    labels               = optional(map(string), {})
    taints = optional(list(object({
      key    = string
      value  = string
      effect = string
    })), [])
  }))
}

# ---- AWS Load Balancer Controller ----
variable "lbc_namespace" {
  type = string
}

variable "lbc_service_account_name" {
  type = string
}

variable "lbc_chart_repository" {
  type = string
}

variable "lbc_chart_version" {
  type        = string
  description = "aws-load-balancer-controller Helm chart version (exact)"
}

variable "lbc_image_repository_name" {
  type = string
}

variable "lbc_image_tag" {
  type        = string
  description = "Controller image tag mirrored into private ECR (mirror/images.json)"
}

variable "lbc_replicas" {
  type = number
}

variable "lbc_enable_shield" {
  type = bool
}

variable "lbc_enable_waf" {
  type = bool
}

variable "lbc_enable_wafv2" {
  type = bool
}

variable "lbc_helm_timeout" {
  type = number
}

# ---- Istio ----
variable "istio_namespace" {
  type = string
}

variable "istio_chart_repository" {
  type = string
}

variable "istio_version" {
  type        = string
  description = "Istio chart version and image tag (exact); the pilot and proxyv2 images must be mirrored into ECR with this tag"
}

variable "istio_replicas" {
  type = number
}

variable "istio_resources" {
  type = object({
    requests = map(string)
    limits   = map(string)
  })
}

variable "istio_access_log_file" {
  type = string
}

variable "istio_access_log_encoding" {
  type = string
}

variable "istio_helm_wait" {
  type = bool
}

variable "istio_helm_timeout" {
  type = number
}

variable "istio_gateways" {
  type = map(object({
    namespace    = string
    release_name = string
    host         = string
    nlb_name     = string
  }))
}

variable "istio_gateway_replicas" {
  type = number
}

variable "istio_gateway_resources" {
  type = object({
    requests = map(string)
    limits   = map(string)
  })
}

variable "istio_gateway_service_port" {
  type = number
}

variable "istio_gateway_target_port" {
  type = number
}

variable "istio_gateway_health_check_port" {
  type = number
}

variable "istio_gateway_health_check_path" {
  type = string
}

variable "istio_gateway_tls_rsa_bits" {
  type = number
}

variable "istio_gateway_tls_validity_hours" {
  type = number
}

