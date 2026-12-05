# Certificates for the Cognito custom domains are imported into ACM (us-east-1) by the import-acm-cert workflow
data "aws_ssm_parameter" "auth_cert" {
  for_each = var.pools
  name     = each.value.auth_cert_ssm
}

locals {
  users = merge([
    for pk, p in var.pools : {
      for u in p.test_users : "${pk}/${u}" => { pool = pk, user = u, self_signup = p.self_signup }
    }
  ]...)
}

resource "aws_cognito_user_pool" "this" {
  for_each = var.pools

  name                     = each.value.pool_name
  username_attributes      = each.value.self_signup ? ["email"] : null
  auto_verified_attributes = each.value.self_signup ? ["email"] : []
  tags                     = var.tags
  mfa_configuration        = each.value.mfa

  # MFA with an authenticator app (TOTP); no SMS, so there is no SMS cost or role to set up
  dynamic "software_token_mfa_configuration" {
    for_each = each.value.mfa == "OFF" ? [] : [1]
    content {
      enabled = true
    }
  }

  admin_create_user_config {
    allow_admin_create_user_only = !each.value.self_signup
  }
}

resource "aws_cognito_resource_server" "this" {
  for_each = var.pools

  identifier   = each.value.resource_server_id
  name         = each.value.resource_server_id
  user_pool_id = aws_cognito_user_pool.this[each.key].id

  dynamic "scope" {
    for_each = each.value.scopes
    content {
      scope_name        = scope.value
      scope_description = "Call ${split(".", scope.value)[0]}"
    }
  }
}

resource "aws_cognito_user_pool_domain" "this" {
  for_each = var.pools

  domain          = each.value.auth_domain
  certificate_arn = nonsensitive(data.aws_ssm_parameter.auth_cert[each.key].value)
  user_pool_id    = aws_cognito_user_pool.this[each.key].id
}

# Browser client (public, authorization code + PKCE)
resource "aws_cognito_user_pool_client" "web" {
  for_each = var.pools

  name         = each.value.web_client.name
  user_pool_id = aws_cognito_user_pool.this[each.key].id

  generate_secret                      = false
  allowed_oauth_flows_user_pool_client = true
  allowed_oauth_flows                  = ["code"]
  allowed_oauth_scopes                 = concat(["openid", "email", "profile", "phone", "aws.cognito.signin.user.admin"], [for s in each.value.web_client.scopes : "${aws_cognito_resource_server.this[each.key].identifier}/${s}"])
  supported_identity_providers         = ["COGNITO"]
  callback_urls                        = each.value.web_client.callback_urls
  logout_urls                          = each.value.web_client.logout_urls
  explicit_auth_flows                  = ["ALLOW_REFRESH_TOKEN_AUTH"]
  prevent_user_existence_errors        = "LEGACY" # lets the storefront say "no account found" on password reset (a practice project; keep ENABLED in production)

  access_token_validity = each.value.web_client.token_minutes
  id_token_validity     = each.value.web_client.token_minutes
  token_validity_units {
    access_token = "minutes"
    id_token     = "minutes"
  }

  depends_on = [aws_cognito_resource_server.this]
}

# Test users: passwords are random and saved in Secrets Manager (the sandbox is rebuilt, so they change each time)
resource "random_password" "user" {
  for_each = local.users

  length           = var.test_password_length
  min_upper        = 1
  min_lower        = 1
  min_numeric      = 1
  min_special      = 1
  override_special = "!@#$%"
}

resource "aws_cognito_user" "this" {
  for_each = local.users

  user_pool_id   = aws_cognito_user_pool.this[each.value.pool].id
  username       = each.value.user
  password       = random_password.user[each.key].result
  message_action = "SUPPRESS"
  attributes     = each.value.self_signup ? { email = each.value.user, email_verified = "true" } : {}
}

resource "aws_secretsmanager_secret" "test_users" {
  name                    = "${var.secret_prefix}/test-users"
  recovery_window_in_days = 0
  tags                    = var.tags
}

resource "aws_secretsmanager_secret_version" "test_users" {
  secret_id = aws_secretsmanager_secret.test_users.id
  secret_string = jsonencode({
    for pk, p in var.pools : pk => { for u in p.test_users : u => random_password.user["${pk}/${u}"].result }
  })
}

# Values the web apps read at deploy time
resource "aws_ssm_parameter" "web" {
  for_each = merge([
    for pk, p in var.pools : {
      "${var.ssm_prefix}/cognito/${pk}/web-client-id" = aws_cognito_user_pool_client.web[pk].id
      "${var.ssm_prefix}/cognito/${pk}/domain"        = p.auth_domain
      "${var.ssm_prefix}/cognito/${pk}/issuer"        = "https://cognito-idp.${var.aws_region}.amazonaws.com/${aws_cognito_user_pool.this[pk].id}"
    }
  ]...)

  name  = each.key
  type  = "String"
  value = each.value
  tags  = var.tags
}
