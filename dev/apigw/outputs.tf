# Add these as CNAME records at the DNS provider (name = the host, target = this value)
output "regional_domain_names" {
  value = { for k, d in aws_api_gateway_domain_name.this : d.domain_name => d.regional_domain_name }
}

output "rest_api_ids" {
  value = { for k, a in aws_api_gateway_rest_api.this : k => a.id }
}

# CNAME records for the public sites (name = the host, target = this value)
output "site_domain_names" {
  value = { for k, d in aws_api_gateway_domain_name.site : d.domain_name => d.regional_domain_name }
}
