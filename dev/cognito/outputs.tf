output "pool_arns" { value = { for k, p in aws_cognito_user_pool.this : k => p.arn } }
output "pool_ids" { value = { for k, p in aws_cognito_user_pool.this : k => p.id } }
output "resource_server_ids" { value = { for k, r in aws_cognito_resource_server.this : k => r.identifier } }
output "web_client_ids" { value = { for k, c in aws_cognito_user_pool_client.web : k => c.id } }
output "issuers" { value = { for k, p in aws_cognito_user_pool.this : k => "https://cognito-idp.${var.aws_region}.amazonaws.com/${p.id}" } }
output "test_users_secret_arn" { value = aws_secretsmanager_secret.test_users.arn }

# Add these as CNAME records at the DNS provider (name = the auth domain, target = this value)
output "auth_domain_cnames" { value = { for k, d in aws_cognito_user_pool_domain.this : d.domain => d.cloudfront_distribution } }
