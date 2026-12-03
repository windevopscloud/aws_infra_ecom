variable "environment" { type = string }
variable "aws_region" { type = string }
variable "cluster_name" { type = string }
variable "oidc_provider_arn" { type = string }
variable "oidc_provider_url" { type = string }
variable "vpc_id" { type = string }
variable "private_subnet_ids" { type = list(string) }
variable "tags" { type = map(string) }

variable "namespace" {
  type        = string
  description = "Namespace of the controller; also used in the IAM trust policy"
}

variable "service_account_name" {
  type        = string
  description = "Controller service account; also used in the IAM trust policy"
}

variable "chart_repository" {
  type        = string
  description = "Helm repository of the aws-load-balancer-controller chart"
}

variable "chart_version" {
  type        = string
  description = "aws-load-balancer-controller Helm chart version (exact)"
}

variable "image_repository_name" {
  type        = string
  description = "Name of the private ECR repository that holds the mirrored controller image"
}

variable "image_tag" {
  type        = string
  description = "Controller image tag mirrored into private ECR (mirror/images.json)"
}

variable "replicas" {
  type        = number
  description = "Controller replicas"
}

variable "enable_shield" {
  type        = bool
  description = "Let the controller call the Shield API (no VPC endpoint for it)"
}

variable "enable_waf" {
  type        = bool
  description = "Let the controller call the WAF classic API"
}

variable "enable_wafv2" {
  type        = bool
  description = "Let the controller call the WAFv2 API"
}

variable "helm_timeout" {
  type        = number
  description = "Seconds to wait for the Helm release"
}
