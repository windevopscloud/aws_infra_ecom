variable "environment" { type = string }
variable "private_subnet_ids" { type = list(string) }
variable "node_security_group_id" { type = string }

variable "istiod_id" {
  type        = string
  description = "Not used directly: makes the gateways install after istiod"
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
  description = "One internal NLB and one gateway deployment per key"
}

variable "replicas" {
  type        = number
  description = "Replicas per gateway"
}

variable "resources" {
  type = object({
    requests = map(string)
    limits   = map(string)
  })
  description = "Gateway pod CPU and memory requests and limits"
}

variable "service_port" {
  type        = number
  description = "Port the NLB listens on"
}

variable "target_port" {
  type        = number
  description = "Port the gateway pod listens on for TLS traffic"
}

variable "health_check_port" {
  type        = number
  description = "Istio gateway readiness port"
}

variable "health_check_path" {
  type = string
}

variable "tls_rsa_bits" {
  type = number
}

variable "tls_validity_hours" {
  type        = number
  description = "Validity of the self-signed gateway certificate"
}

variable "helm_wait" {
  type = bool
}

variable "helm_timeout" {
  type = number
}
