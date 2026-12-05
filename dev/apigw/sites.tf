# Public sites that are not part of the Cognito protected API (for example Grafana): one REST API per site with its own
# custom domain and WAF, no authorizer (the site has its own login), every path sent to a path prefix on an Istio ingress gateway.
# The WAF has a rate limit and, when allowed_cidrs is set, lets only those addresses in.
data "aws_ssm_parameter" "site_cert" {
  for_each = var.sites
  name     = each.value.cert_ssm
}

resource "aws_api_gateway_rest_api" "site" {
  for_each             = var.sites
  name                 = "${var.environment}-ecom-${each.key}-site"
  security_policy      = var.security_policy
  endpoint_access_mode = var.endpoint_access_mode
  # pages, fonts and images pass through unchanged
  binary_media_types = ["*/*"]
  tags               = var.tags

  endpoint_configuration {
    types = ["REGIONAL"]
  }
}

resource "aws_api_gateway_resource" "site_proxy" {
  for_each    = var.sites
  rest_api_id = aws_api_gateway_rest_api.site[each.key].id
  parent_id   = aws_api_gateway_rest_api.site[each.key].root_resource_id
  path_part   = "{proxy+}"
}

resource "aws_api_gateway_method" "site_root" {
  for_each      = var.sites
  rest_api_id   = aws_api_gateway_rest_api.site[each.key].id
  resource_id   = aws_api_gateway_rest_api.site[each.key].root_resource_id
  http_method   = "ANY"
  authorization = "NONE"
}

resource "aws_api_gateway_method" "site_proxy" {
  for_each           = var.sites
  rest_api_id        = aws_api_gateway_rest_api.site[each.key].id
  resource_id        = aws_api_gateway_resource.site_proxy[each.key].id
  http_method        = "ANY"
  authorization      = "NONE"
  request_parameters = { "method.request.path.proxy" = true }
}

resource "aws_api_gateway_integration" "site_root" {
  for_each                = var.sites
  rest_api_id             = aws_api_gateway_rest_api.site[each.key].id
  resource_id             = aws_api_gateway_rest_api.site[each.key].root_resource_id
  http_method             = aws_api_gateway_method.site_root[each.key].http_method
  type                    = "HTTP_PROXY"
  integration_http_method = "ANY"
  uri                     = "https://${each.value.upstream_host}/${each.value.upstream_prefix}/"
  connection_type         = "VPC_LINK"
  connection_id           = aws_api_gateway_vpc_link.this[each.value.gateway].id

  tls_config {
    insecure_skip_verification = var.insecure_skip_verification
  }
}

resource "aws_api_gateway_integration" "site_proxy" {
  for_each                = var.sites
  rest_api_id             = aws_api_gateway_rest_api.site[each.key].id
  resource_id             = aws_api_gateway_resource.site_proxy[each.key].id
  http_method             = aws_api_gateway_method.site_proxy[each.key].http_method
  type                    = "HTTP_PROXY"
  integration_http_method = "ANY"
  uri                     = "https://${each.value.upstream_host}/${each.value.upstream_prefix}/{proxy}"
  connection_type         = "VPC_LINK"
  connection_id           = aws_api_gateway_vpc_link.this[each.value.gateway].id
  request_parameters      = { "integration.request.path.proxy" = "method.request.path.proxy" }

  tls_config {
    insecure_skip_verification = var.insecure_skip_verification
  }
}

resource "aws_api_gateway_deployment" "site" {
  for_each    = var.sites
  rest_api_id = aws_api_gateway_rest_api.site[each.key].id

  triggers = {
    redeploy = sha1(jsonencode([
      each.value.upstream_host,
      each.value.upstream_prefix,
      aws_api_gateway_integration.site_root[each.key].uri,
      aws_api_gateway_integration.site_proxy[each.key].uri,
    ]))
  }

  lifecycle {
    create_before_destroy = true
  }

  depends_on = [
    aws_api_gateway_integration.site_root,
    aws_api_gateway_integration.site_proxy,
  ]
}

resource "aws_api_gateway_stage" "site" {
  for_each      = var.sites
  rest_api_id   = aws_api_gateway_rest_api.site[each.key].id
  deployment_id = aws_api_gateway_deployment.site[each.key].id
  stage_name    = var.stage_name
  tags          = var.tags
}

resource "aws_api_gateway_method_settings" "site" {
  for_each    = var.sites
  rest_api_id = aws_api_gateway_rest_api.site[each.key].id
  stage_name  = aws_api_gateway_stage.site[each.key].stage_name
  method_path = "*/*"

  settings {
    throttling_rate_limit  = each.value.rate
    throttling_burst_limit = each.value.burst
  }
}

resource "aws_api_gateway_domain_name" "site" {
  for_each                 = var.sites
  domain_name              = each.value.host
  regional_certificate_arn = nonsensitive(data.aws_ssm_parameter.site_cert[each.key].value)
  security_policy          = var.security_policy
  endpoint_access_mode     = var.endpoint_access_mode
  tags                     = var.tags

  endpoint_configuration {
    types = ["REGIONAL"]
  }
}

resource "aws_api_gateway_base_path_mapping" "site" {
  for_each    = var.sites
  api_id      = aws_api_gateway_rest_api.site[each.key].id
  stage_name  = aws_api_gateway_stage.site[each.key].stage_name
  domain_name = aws_api_gateway_domain_name.site[each.key].domain_name
}

resource "aws_wafv2_ip_set" "site_allowed" {
  for_each           = { for k, s in var.sites : k => s if length(s.allowed_cidrs) > 0 }
  name               = "${var.environment}-ecom-${each.key}-site-allowed"
  scope              = "REGIONAL"
  ip_address_version = "IPV4"
  addresses          = each.value.allowed_cidrs
  tags               = var.tags
}

resource "aws_wafv2_web_acl" "site" {
  for_each = var.sites
  name     = "${var.environment}-ecom-${each.key}-site-acl"
  scope    = "REGIONAL"
  tags     = var.tags

  default_action {
    allow {}
  }

  # only when allowed_cidrs is set: everything outside those addresses is blocked
  dynamic "rule" {
    for_each = contains(keys(aws_wafv2_ip_set.site_allowed), each.key) ? [1] : []
    content {
      name     = "allowed-addresses-only"
      priority = 0

      action {
        block {}
      }

      statement {
        not_statement {
          statement {
            ip_set_reference_statement {
              arn = aws_wafv2_ip_set.site_allowed[each.key].arn
            }
          }
        }
      }

      visibility_config {
        cloudwatch_metrics_enabled = true
        metric_name                = "${each.key}-site-allowed"
        sampled_requests_enabled   = true
      }
    }
  }

  rule {
    name     = "managed"
    priority = 1

    override_action {
      none {}
    }

    statement {
      managed_rule_group_statement {
        name        = var.waf_managed_rule_group
        vendor_name = "AWS"
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "${each.key}-site-managed"
      sampled_requests_enabled   = true
    }
  }

  rule {
    name     = "rate-per-ip"
    priority = 2

    action {
      block {}
    }

    statement {
      rate_based_statement {
        limit              = each.value.waf_rate_limit
        aggregate_key_type = "IP"
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "${each.key}-site-rate"
      sampled_requests_enabled   = true
    }
  }

  visibility_config {
    cloudwatch_metrics_enabled = true
    metric_name                = "${each.key}-site-acl"
    sampled_requests_enabled   = true
  }
}

resource "aws_wafv2_web_acl_association" "site" {
  for_each     = var.sites
  resource_arn = aws_api_gateway_stage.site[each.key].arn
  web_acl_arn  = aws_wafv2_web_acl.site[each.key].arn
}
