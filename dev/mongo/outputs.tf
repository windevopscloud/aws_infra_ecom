output "hosts" {
  description = "Replica set members (TLS required, replicaSet name = cluster name)"
  value       = local.hosts_string
}

output "replica_set" {
  value = local.name
}

output "ca_configmap" {
  description = "ConfigMap with ca.crt in the mongodb namespace (the same CA is in each user secret as ca_pem)"
  value       = kubernetes_config_map_v1.ca.metadata[0].name
}

output "user_secret_arns" {
  description = "Secrets Manager secret per user (username, password, hosts, uri, ca_pem)"
  value       = { for k, s in aws_secretsmanager_secret.user : k => s.arn }
}
