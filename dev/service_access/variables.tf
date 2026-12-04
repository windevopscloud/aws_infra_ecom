variable "aws_region" {
  description = "AWS region"
  type        = string
}

variable "cluster_name" {
  description = "EKS cluster name, used as the role name prefix"
  type        = string
}

variable "oidc_provider_arn" {
  description = "ARN of the cluster's IAM OIDC provider"
  type        = string
}

variable "oidc_provider_url" {
  description = "URL of the cluster's IAM OIDC provider"
  type        = string
}

variable "namespace" {
  description = "Kubernetes namespace of the services"
  type        = string
}

variable "services" {
  description = "One entry per service: the Secrets Manager secret names its pods may read (the service account has the same name as the service)"
  type = map(object({
    secrets = list(string)
  }))
}

variable "tags" {
  description = "Tags for the roles"
  type        = map(string)
  default     = {}
}
