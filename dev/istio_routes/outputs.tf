output "gateway_names" {
  value = { for k, v in var.gateways : k => "${v.release_name}-gw" }
}
