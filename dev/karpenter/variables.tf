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

variable "karpenter_version" {
  type        = string
  description = "Karpenter Helm chart version (exact). 1.9 or later is needed for Kubernetes 1.35"
}

variable "karpenter_image_tag" {
  type        = string
  description = "Controller image tag mirrored into private ECR; keep equal to the chart version"
}

variable "general_capacity_types" {
  type        = list(string)
  description = "spot and/or on-demand for the general pool"
}

variable "general_instance_types" {
  type        = list(string)
  description = "general pool (spot first, on-demand fallback): many similar types so spot has more capacity pools to pick from"
}

variable "general_cpu_limit" {
  type        = number
  description = "Total vCPU the general pool may add (stops runaway scale-up)"
}

variable "stable_capacity_types" {
  type        = list(string)
  description = "capacity types for the stable pool (stateful workloads); keep [\"on-demand\"]"
}

variable "stable_instance_types" {
  type        = list(string)
  description = "stable pool (on-demand only): stateful workloads"
}

variable "stable_cpu_limit" {
  type        = number
  description = "Total vCPU the stable pool may add"
}

variable "consolidate_after" {
  type        = string
  description = "How long a node must be empty or under-used before Karpenter removes or replaces it"
}

variable "node_volume_size" {
  type        = number
  description = "Root disk size in GiB for Karpenter nodes"
}
