variable "environment" { type = string }
variable "aws_region" { type = string }

# Not used directly: passing the OIDC ARN makes Istio install after the EKS cluster exists
variable "oidc_provider_arn" { type = string }

variable "namespace" {
  type        = string
  description = "Namespace of istio-base and istiod"
}

variable "chart_repository" {
  type        = string
  description = "Helm repository of the Istio charts"
}

variable "istio_version" {
  type        = string
  description = "Istio chart version and image tag (exact); the pilot and proxyv2 images must be mirrored into ECR with this tag"
}

variable "replicas" {
  type        = number
  description = "istiod replicas"
}

variable "autoscale_enabled" {
  type        = bool
  description = "istiod HorizontalPodAutoscaler; false keeps replicas fixed"
}

variable "resources" {
  type = object({
    requests = map(string)
    limits   = map(string)
  })
  description = "istiod CPU and memory requests and limits"
}

variable "access_log_file" {
  type        = string
  description = "Where the gateways write access logs; /dev/stdout lets the log shipper pick them up"
}

variable "access_log_encoding" {
  type        = string
  description = "JSON or TEXT"
}

variable "helm_wait" {
  type        = bool
  description = "Wait for istiod to become ready (the images must already be in ECR)"
}

variable "helm_timeout" {
  type        = number
  description = "Seconds to wait for each Helm release"
}
