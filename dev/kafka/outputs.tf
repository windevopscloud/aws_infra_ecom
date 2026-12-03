output "bootstrap_servers" {
  description = "Bootstrap address for clients inside the cluster (TLS)"
  value       = "${var.cluster.name}-kafka-bootstrap.${var.namespace}.svc:${var.cluster.listener.port}"
}

output "cluster_ca_secret" {
  description = "Secret with the cluster CA certificate (ca.crt) that clients must trust"
  value       = "${var.cluster.name}-cluster-ca-cert"
}

output "user_secrets" {
  description = "Secret per KafkaUser with user.crt, user.key and ca.crt"
  value       = { for k, _ in var.users : k => k }
}
