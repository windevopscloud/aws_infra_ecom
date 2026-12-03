output "gateway_namespaces" {
  value = { for k, v in var.gateways : k => v.namespace }
}

output "tls_secret_names" {
  value = { for k, v in kubernetes_secret_v1.gw_tls : k => v.metadata[0].name }
}
