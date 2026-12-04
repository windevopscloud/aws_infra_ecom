output "host" {
  description = "Client service inside the cluster (TLS only, username and password)"
  value       = "${local.client_host}:${var.cluster.port}"
}

output "datacenter" {
  value = local.dc
}

output "user_secret_arns" {
  description = "Secrets Manager secret per login (username, password, host, port, datacenter, ca_pem)"
  value = merge(
    { (var.cluster.superuser_name) = aws_secretsmanager_secret.superuser.arn },
    { for k, s in aws_secretsmanager_secret.user : k => s.arn }
  )
}
