variable "environment" { type = string }
variable "aws_region" { type = string }
variable "cluster_name" { type = string }
variable "cluster_endpoint" { type = string }
variable "oidc_provider_arn" { type = string }
variable "oidc_provider_url" { type = string }
variable "node_role_name" { type = string }
variable "node_role_arn" { type = string }
variable "node_security_group_id" { type = string }
variable "subnet_ids" { type = list(string) }
variable "tags" { type = map(string) }

variable "namespace" {
  type        = string
  description = "Namespace of the Karpenter controller and of the node pool releases"
}

variable "service_account_name" {
  type        = string
  description = "Controller service account; also used in the IAM trust policy"
}

variable "chart_repository" {
  type        = string
  description = "OCI repository of the karpenter and karpenter-crd charts"
}

variable "karpenter_version" {
  type        = string
  description = "Karpenter Helm chart version (exact). 1.9 or later is needed for Kubernetes 1.35"
}

variable "karpenter_image_repository_name" {
  type        = string
  description = "Name of the private ECR repository that holds the mirrored controller image"
}

variable "karpenter_image_tag" {
  type        = string
  description = "Controller image tag mirrored into private ECR; keep equal to the chart version"
}

variable "replicas" {
  type        = number
  description = "Controller replicas"
}

variable "controller_resources" {
  type = object({
    requests = map(string)
    limits   = map(string)
  })
  description = "Controller CPU and memory requests and limits"
}

variable "isolated_vpc" {
  type        = bool
  description = "true when the pricing API cannot be reached (no VPC endpoint for it)"
}

variable "helm_timeout" {
  type        = number
  description = "Seconds to wait for each Helm release"
}

variable "interruption_queue_retention_seconds" {
  type        = number
  description = "How long an unread interruption message stays in the queue"
}

variable "ami_alias" {
  type        = string
  description = "AMI alias for all node pools, for example al2023@latest"
}

variable "node_volume_size" {
  type        = number
  description = "Root disk size in GiB for Karpenter nodes"
}

variable "nodepools" {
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
  description = "One NodePool and EC2NodeClass per key"
}

variable "imds_hop_limit" {
  type        = number
  description = "Hop limit of the instance metadata service on Karpenter nodes. 1 = pods cannot read the node's IAM credentials; 2 = they can"
}
