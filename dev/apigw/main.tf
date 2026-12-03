# Shared: locals, NLB lookup, VPC links, REST APIs, authorizers

data "aws_region" "current" {}

locals {
  routes = merge([
    for k, a in var.apis : {
      for r, scope in a.routes : "${k}-${r}" => { api = k, name = r, scope = "${var.resource_server_ids[a.pool]}/${scope}" }
    }
  ]...)

  open_routes = merge([
    for k, a in var.apis : {
      for r in a.open_routes : "${k}-${r}" => { api = k, name = r }
    }
  ]...)

  apis_with_open = { for k, a in var.apis : k => a if length(a.open_routes) > 0 }
  waf_apis       = { for k, a in var.apis : k => a if a.waf_rate_limit != null }
  regional_apis  = { for k, a in var.apis : k => a if !a.private }
  private_apis   = { for k, a in var.apis : k => a if a.private }
  vpce_id        = one(aws_vpc_endpoint.execute_api[*].id)
}

# The NLBs are created by the AWS Load Balancer Controller after the Istio ingress gateway Services exist,
# so wait until they are active before looking them up.
resource "terraform_data" "wait_nlb" {
  for_each = var.apis
  input    = var.istio_ingress_id

  provisioner "local-exec" {
    interpreter = ["/bin/bash", "-c"]
    command     = <<-EOT
      for i in $(seq 1 ${var.nlb_wait_attempts}); do
        state=$(aws elbv2 describe-load-balancers --names ${each.value.nlb_name} --region ${data.aws_region.current.region} --query 'LoadBalancers[0].State.Code' --output text 2>/dev/null || true)
        if [ "$state" = "active" ]; then
          echo "NLB ${each.value.nlb_name} is active"
          exit 0
        fi
        echo "waiting for NLB ${each.value.nlb_name} (state: $${state:-not created yet}) $i/${var.nlb_wait_attempts}"
        sleep ${var.nlb_wait_interval_seconds}
      done
      echo "NLB ${each.value.nlb_name} not active in time. Check the AWS Load Balancer Controller pod and the Istio ingress gateway Service." >&2
      exit 1
    EOT
  }
}

data "aws_lb" "nlb" {
  for_each   = var.apis
  name       = each.value.nlb_name
  depends_on = [terraform_data.wait_nlb]
}

# Certificates are imported into ACM by the import-acm-cert workflow, which publishes the ARNs here
data "aws_ssm_parameter" "cert" {
  for_each = var.apis
  name     = each.value.cert_ssm
}

resource "aws_api_gateway_vpc_link" "this" {
  for_each    = var.apis
  name        = "${var.environment}-ecom-${each.key}-vpclink"
  target_arns = [data.aws_lb.nlb[each.key].arn]
  tags        = var.tags

  lifecycle {
    ignore_changes = [target_arns]
  }
}

resource "aws_api_gateway_rest_api" "this" {
  for_each             = var.apis
  name                 = "${var.environment}-ecom-${each.key}-api"
  security_policy      = var.security_policy
  endpoint_access_mode = var.endpoint_access_mode
  tags                 = var.tags

  endpoint_configuration {
    types            = [each.value.private ? "PRIVATE" : "REGIONAL"]
    vpc_endpoint_ids = each.value.private ? [local.vpce_id] : null
    ip_address_type  = each.value.private ? var.private_api_ip_address_type : null
  }
}

resource "aws_api_gateway_authorizer" "cognito" {
  for_each        = var.apis
  name            = "cognito"
  rest_api_id     = aws_api_gateway_rest_api.this[each.key].id
  type            = "COGNITO_USER_POOLS"
  provider_arns   = [var.pool_arns[each.value.pool]]
  identity_source = "method.request.header.Authorization"
}
