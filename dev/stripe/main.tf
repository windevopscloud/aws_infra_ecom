# The Stripe test keys live in Secrets Manager. Terraform only creates the secret with placeholder values and never overwrites
# the keys afterwards (ignore_changes): put the real values in with
#   aws secretsmanager put-secret-value --secret-id <secret name> --secret-string '{"secret_key":"sk_test_...","publishable_key":"pk_test_...","webhook_secret":"whsec_..."}'
resource "aws_secretsmanager_secret" "this" {
  name                    = var.config.secret_name
  recovery_window_in_days = var.config.secret_recovery_days
  tags                    = var.tags
}

resource "aws_secretsmanager_secret_version" "this" {
  secret_id = aws_secretsmanager_secret.this.id
  secret_string = jsonencode({
    secret_key      = var.config.placeholder
    publishable_key = var.config.placeholder
    webhook_secret  = var.config.placeholder
  })

  lifecycle {
    ignore_changes = [secret_string]
  }
}
