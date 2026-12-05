output "namespace" {
  value = kubernetes_namespace_v1.observability.metadata[0].name
}

output "grafana_admin_secret" {
  description = "Secrets Manager secret with the Grafana admin login"
  value       = aws_secretsmanager_secret.grafana_admin.name
}
