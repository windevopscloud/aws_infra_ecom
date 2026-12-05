output "cluster_name" {
  value = module.eks.cluster_name
}

output "cluster_endpoint" {
  value = module.eks.cluster_endpoint
}

output "oidc_provider_arn" {
  value = module.eks.oidc_provider_arn
}

output "bundles_bucket" {
  value = module.tools.bundles_bucket
}

# Add these as CNAME records at the DNS provider (host = the key, target = the value)
output "dns_cname_api" {
  description = "Public API Gateway custom domain -> regional domain name"
  value       = module.apigw.regional_domain_names
}

output "dns_cname_auth" {
  description = "Cognito custom domains -> CloudFront distribution"
  value       = module.cognito.auth_domain_cnames
}

output "dns_cname_sites" {
  description = "Public site custom domains (grafana-ecom, ...) -> regional domain name"
  value       = module.apigw.site_domain_names
}

output "rds_address" {
  value = module.rds.address
}

output "rds_master_secret_arn" {
  value = module.rds.master_secret_arn
}

output "redis_address" {
  value = module.redis.address
}

output "redis_secret_arn" {
  value = module.redis.secret_arn
}

output "mongo_hosts" {
  value = module.mongo.hosts
}

output "mongo_user_secret_arns" {
  value = module.mongo.user_secret_arns
}

output "rabbitmq_host" {
  value = module.rabbitmq.host
}

output "rabbitmq_user_secret_arns" {
  value = module.rabbitmq.user_secret_arns
}

output "cassandra_host" {
  value = module.cassandra.host
}

output "cassandra_user_secret_arns" {
  value = module.cassandra.user_secret_arns
}
