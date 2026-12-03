variable "environment" { type = string }
variable "aws_region" { type = string }
variable "cluster_name" { type = string }
variable "oidc_provider_arn" { type = string }
variable "oidc_provider_url" { type = string }
variable "vpc_id" { type = string }
variable "private_subnet_ids" { type = list(string) }
variable "tags" { type = map(string) }

variable "chart_version" {
  type        = string
  description = "aws-load-balancer-controller Helm chart version (exact)"
}

variable "image_tag" {
  type        = string
  description = "Controller image tag mirrored into private ECR (mirror/images.json)"
}
