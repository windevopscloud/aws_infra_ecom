output "gateway_namespaces" {
  value = { for k, v in var.gateways : k => v.namespace }
}

output "tls_secret_names" {
  description = "Kubernetes TLS Secret per Istio ingress gateway (credentialName for Istio Gateway objects)"
  value       = { for k, v in var.gateways : k => "${k}${var.tls_secret_suffix}" }
}
