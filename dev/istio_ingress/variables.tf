variable "environment" { type = string }
variable "private_subnet_ids" { type = list(string) }
variable "node_security_group_id" { type = string }

variable "istiod_id" {
  type        = string
  description = "Not used directly: makes the Istio ingress gateways install after istiod"
}

variable "chart_repository" {
  type        = string
  description = "Helm repository of the Istio charts"
}

variable "istio_version" {
  type        = string
  description = "gateway chart version (same as istiod)"
}

variable "gateways" {
  type = map(object({
    namespace    = string
    release_name = string
    host         = string
    nlb_name     = string
  }))
  description = "One internal NLB and one Istio ingress gateway deployment per key"
}

variable "replicas" {
  type        = number
  description = "Replicas per Istio ingress gateway"
}

variable "resources" {
  type = object({
    requests = map(string)
    limits   = map(string)
  })
  description = "Istio ingress gateway pod CPU and memory requests and limits"
}

variable "service_port" {
  type        = number
  description = "Port the NLB listens on"
}

variable "target_port" {
  type        = number
  description = "Port the Istio ingress gateway pod listens on for TLS traffic"
}

variable "health_check_port" {
  type        = number
  description = "Istio gateway readiness port"
}

variable "health_check_path" {
  type = string
}

variable "tls_secret_name" {
  type        = string
  description = "Secrets Manager secret with the wildcard certificate (JSON)"
}

variable "tls_json_certificate_key" {
  type        = string
  description = "JSON key holding the certificate chain PEM"
}

variable "tls_json_private_key_key" {
  type        = string
  description = "JSON key holding the private key PEM"
}

variable "tls_secret_suffix" {
  type        = string
  description = "Kubernetes TLS Secret name is <gateway key><suffix>"
}

variable "tls_mount_path" {
  type        = string
  description = "Mount path of the CSI volume in the Istio ingress gateway pod"
}

variable "aws_region" {
  type = string
}

variable "cluster_name" {
  type = string
}

variable "oidc_provider_arn" {
  type = string
}

variable "oidc_provider_url" {
  type = string
}

variable "tags" {
  type    = map(string)
  default = {}
}

variable "helm_wait" {
  type = bool
}

variable "helm_timeout" {
  type = number
}

variable "prerequisites_id" {
  description = "Ordering only: id of the resource that waits for the load balancer controller and EKS add-ons"
  type        = string
}
