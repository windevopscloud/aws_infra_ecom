# Public (REGIONAL) APIs: custom domain with the imported certificate, base path mapping, WAF
resource "aws_api_gateway_domain_name" "this" {
  for_each                 = local.regional_apis
  domain_name              = each.value.host
  regional_certificate_arn = nonsensitive(data.aws_ssm_parameter.cert[each.key].value)
  security_policy          = var.security_policy
  endpoint_access_mode     = var.endpoint_access_mode
  tags                     = var.tags

  endpoint_configuration {
    types = ["REGIONAL"]
  }
}

resource "aws_api_gateway_base_path_mapping" "this" {
  for_each    = local.regional_apis
  api_id      = aws_api_gateway_rest_api.this[each.key].id
  stage_name  = aws_api_gateway_stage.live[each.key].stage_name
  domain_name = aws_api_gateway_domain_name.this[each.key].domain_name
}

resource "aws_wafv2_web_acl" "this" {
  for_each = local.waf_apis
  name     = "${var.environment}-ecom-${each.key}-acl"
  scope    = "REGIONAL"
  tags     = var.tags

  default_action {
    allow {}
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
      metric_name                = "${each.key}-managed"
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
      metric_name                = "${each.key}-rate"
      sampled_requests_enabled   = true
    }
  }

  visibility_config {
    cloudwatch_metrics_enabled = true
    metric_name                = "${each.key}-acl"
    sampled_requests_enabled   = true
  }
}

resource "aws_wafv2_web_acl_association" "this" {
  for_each     = local.waf_apis
  resource_arn = aws_api_gateway_stage.live[each.key].arn
  web_acl_arn  = aws_wafv2_web_acl.this[each.key].arn
}
