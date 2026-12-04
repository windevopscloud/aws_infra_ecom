output "host" {
  description = "Client service inside the cluster (TLS only: AMQPS 5671, management 15671)"
  value       = "${local.client_host}:${local.amqps_port}"
}

output "ca_secret" {
  description = "Secret with ca.crt in the rabbitmq namespace (the same CA is in each user secret as ca_pem)"
  value       = kubernetes_secret_v1.ca.metadata[0].name
}

output "user_secret_arns" {
  description = "Secrets Manager secret per user (username, password, host, uri, ca_pem)"
  value       = { for k, s in aws_secretsmanager_secret.user : k => s.arn }
}
