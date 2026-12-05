variable "gateways" {
  type = map(object({
    namespace    = string
    release_name = string
    host         = string
    nlb_name     = string
  }))
  description = "Istio ingress gateways (same map as the istio_ingress module)"
}

variable "gateway_namespaces" {
  type        = map(string)
  description = "Namespace per Istio ingress gateway (istio_ingress output)"
}

variable "tls_secret_names" {
  type        = map(string)
  description = "Kubernetes TLS Secret per Istio ingress gateway (istio_ingress output)"
}

variable "selector_label" {
  type        = string
  description = "Pod label key that selects the Istio ingress gateway pods; the value is the Helm release name"
}

variable "target_port" {
  type        = number
  description = "Port the Istio ingress gateway pod listens on (the NLB target port)"
}

variable "port_name" {
  type = string
}

variable "tls_mode" {
  type        = string
  description = "Istio TLS mode on the Istio ingress gateway, for example SIMPLE"
}

variable "smoke_routes" {
  type = map(list(object({
    prefix = string
    status = number
    body   = string
  })))
  description = "Temporary fixed responses per Istio ingress gateway key, to test API Gateway to Istio before real services exist"
}

variable "service_routes" {
  type = map(list(object({
    prefix    = string
    service   = string
    namespace = string
    port      = number
    rewrite   = optional(string)
    authority = optional(string)
  })))
  description = "Routes per Istio ingress gateway key: a path prefix sent to a Kubernetes service (plain HTTP inside the cluster). rewrite replaces the matched prefix, authority replaces the Host header"
}

variable "helm_timeout" {
  type = number
}
