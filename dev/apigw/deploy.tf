resource "aws_api_gateway_deployment" "this" {
  for_each    = var.apis
  rest_api_id = aws_api_gateway_rest_api.this[each.key].id

  triggers = {
    redeploy = sha1(jsonencode([
      each.value.routes,
      each.value.open_routes,
      each.value.host,
      [for k, i in aws_api_gateway_integration.route : i.uri if local.routes[k].api == each.key],
      [for k, i in aws_api_gateway_integration.route_proxy : i.uri if local.routes[k].api == each.key],
      [for k, i in aws_api_gateway_integration.open : i.uri if local.open_routes[k].api == each.key],
      each.value.private ? local.vpce_id : "",
      each.value.cors_origin,
      [for k, r in aws_api_gateway_integration_response.cors : r.id if local.cors_resources[k].api == each.key],
    ]))
  }

  lifecycle {
    create_before_destroy = true
  }

  depends_on = [
    aws_api_gateway_integration.route,
    aws_api_gateway_integration.route_proxy,
    aws_api_gateway_integration.open,
    aws_api_gateway_rest_api_policy.private,
    aws_api_gateway_integration_response.cors,
    aws_api_gateway_gateway_response.cors_4xx,
    aws_api_gateway_gateway_response.cors_5xx,
  ]
}

resource "aws_api_gateway_stage" "live" {
  for_each      = var.apis
  rest_api_id   = aws_api_gateway_rest_api.this[each.key].id
  deployment_id = aws_api_gateway_deployment.this[each.key].id
  stage_name    = var.stage_name
  tags          = var.tags
}

resource "aws_api_gateway_method_settings" "all" {
  for_each    = var.apis
  rest_api_id = aws_api_gateway_rest_api.this[each.key].id
  stage_name  = aws_api_gateway_stage.live[each.key].stage_name
  method_path = "*/*"

  settings {
    throttling_rate_limit  = each.value.rate
    throttling_burst_limit = each.value.burst
  }
}
