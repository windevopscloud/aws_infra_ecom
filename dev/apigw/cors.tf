# CORS for the browser UIs. A browser sends OPTIONS (preflight) without the Authorization header, so the Cognito
# authorizer would reject it. Each protected resource gets an OPTIONS method with no authorizer that answers from API Gateway itself.
# The services add Access-Control-Allow-Origin to their own responses (CORS_ALLOW_ORIGIN), API Gateway errors get it from the gateway responses below.
locals {
  cors_apis = { for k, a in var.apis : k => a if a.cors_origin != null }

  cors_resources = merge(
    { for k, r in local.routes : k => { api = r.api, resource_id = aws_api_gateway_resource.route[k].id } if contains(keys(local.cors_apis), r.api) },
    { for k, r in local.routes : "${k}-proxy" => { api = r.api, resource_id = aws_api_gateway_resource.route_proxy[k].id } if contains(keys(local.cors_apis), r.api) },
  )
}

resource "aws_api_gateway_method" "cors" {
  for_each      = local.cors_resources
  rest_api_id   = aws_api_gateway_rest_api.this[each.value.api].id
  resource_id   = each.value.resource_id
  http_method   = "OPTIONS"
  authorization = "NONE"
}

resource "aws_api_gateway_integration" "cors" {
  for_each    = local.cors_resources
  rest_api_id = aws_api_gateway_rest_api.this[each.value.api].id
  resource_id = each.value.resource_id
  http_method = aws_api_gateway_method.cors[each.key].http_method
  type        = "MOCK"

  request_templates = {
    "application/json" = "{\"statusCode\": 200}"
  }
}

resource "aws_api_gateway_method_response" "cors" {
  for_each    = local.cors_resources
  rest_api_id = aws_api_gateway_rest_api.this[each.value.api].id
  resource_id = each.value.resource_id
  http_method = aws_api_gateway_method.cors[each.key].http_method
  status_code = "200"

  response_parameters = {
    "method.response.header.Access-Control-Allow-Origin"  = true
    "method.response.header.Access-Control-Allow-Headers" = true
    "method.response.header.Access-Control-Allow-Methods" = true
    "method.response.header.Access-Control-Max-Age"       = true
  }
}

resource "aws_api_gateway_integration_response" "cors" {
  for_each    = local.cors_resources
  rest_api_id = aws_api_gateway_rest_api.this[each.value.api].id
  resource_id = each.value.resource_id
  http_method = aws_api_gateway_method.cors[each.key].http_method
  status_code = aws_api_gateway_method_response.cors[each.key].status_code

  response_parameters = {
    "method.response.header.Access-Control-Allow-Origin"  = "'${local.cors_apis[each.value.api].cors_origin}'"
    "method.response.header.Access-Control-Allow-Headers" = "'Authorization,Content-Type'"
    "method.response.header.Access-Control-Allow-Methods" = "'GET,POST,PUT,PATCH,DELETE,OPTIONS'"
    "method.response.header.Access-Control-Max-Age"       = "'600'"
  }

  depends_on = [aws_api_gateway_integration.cors]
}

# 401, 403, 429 and 5xx produced by API Gateway itself (no backend involved) need the header too, or the browser hides the real error
resource "aws_api_gateway_gateway_response" "cors_4xx" {
  for_each      = local.cors_apis
  rest_api_id   = aws_api_gateway_rest_api.this[each.key].id
  response_type = "DEFAULT_4XX"

  response_parameters = {
    "gatewayresponse.header.Access-Control-Allow-Origin"  = "'${each.value.cors_origin}'"
    "gatewayresponse.header.Access-Control-Allow-Headers" = "'Authorization,Content-Type'"
  }
}

resource "aws_api_gateway_gateway_response" "cors_5xx" {
  for_each      = local.cors_apis
  rest_api_id   = aws_api_gateway_rest_api.this[each.key].id
  response_type = "DEFAULT_5XX"

  response_parameters = {
    "gatewayresponse.header.Access-Control-Allow-Origin"  = "'${each.value.cors_origin}'"
    "gatewayresponse.header.Access-Control-Allow-Headers" = "'Authorization,Content-Type'"
  }
}
