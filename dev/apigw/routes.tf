# /<api_base_path>/<route> and /<api_base_path>/<route>/{proxy+}: Cognito protected, scope per route
resource "aws_api_gateway_resource" "api" {
  for_each    = var.apis
  rest_api_id = aws_api_gateway_rest_api.this[each.key].id
  parent_id   = aws_api_gateway_rest_api.this[each.key].root_resource_id
  path_part   = var.api_base_path
}

resource "aws_api_gateway_resource" "route" {
  for_each    = local.routes
  rest_api_id = aws_api_gateway_rest_api.this[each.value.api].id
  parent_id   = aws_api_gateway_resource.api[each.value.api].id
  path_part   = each.value.name
}

resource "aws_api_gateway_resource" "route_proxy" {
  for_each    = local.routes
  rest_api_id = aws_api_gateway_rest_api.this[each.value.api].id
  parent_id   = aws_api_gateway_resource.route[each.key].id
  path_part   = "{proxy+}"
}

resource "aws_api_gateway_method" "route" {
  for_each             = local.routes
  rest_api_id          = aws_api_gateway_rest_api.this[each.value.api].id
  resource_id          = aws_api_gateway_resource.route[each.key].id
  http_method          = "ANY"
  authorization        = "COGNITO_USER_POOLS"
  authorizer_id        = aws_api_gateway_authorizer.cognito[each.value.api].id
  authorization_scopes = [each.value.scope]
}

resource "aws_api_gateway_method" "route_proxy" {
  for_each             = local.routes
  rest_api_id          = aws_api_gateway_rest_api.this[each.value.api].id
  resource_id          = aws_api_gateway_resource.route_proxy[each.key].id
  http_method          = "ANY"
  authorization        = "COGNITO_USER_POOLS"
  authorizer_id        = aws_api_gateway_authorizer.cognito[each.value.api].id
  authorization_scopes = [each.value.scope]
  request_parameters   = { "method.request.path.proxy" = true }
}

resource "aws_api_gateway_integration" "route" {
  for_each                = local.routes
  rest_api_id             = aws_api_gateway_rest_api.this[each.value.api].id
  resource_id             = aws_api_gateway_resource.route[each.key].id
  http_method             = aws_api_gateway_method.route[each.key].http_method
  type                    = "HTTP_PROXY"
  integration_http_method = "ANY"
  uri                     = "https://${var.apis[each.value.api].host}/${var.api_base_path}/${each.value.name}"
  connection_type         = "VPC_LINK"
  connection_id           = aws_api_gateway_vpc_link.this[each.value.api].id

  tls_config {
    insecure_skip_verification = var.insecure_skip_verification
  }
}

resource "aws_api_gateway_integration" "route_proxy" {
  for_each                = local.routes
  rest_api_id             = aws_api_gateway_rest_api.this[each.value.api].id
  resource_id             = aws_api_gateway_resource.route_proxy[each.key].id
  http_method             = aws_api_gateway_method.route_proxy[each.key].http_method
  type                    = "HTTP_PROXY"
  integration_http_method = "ANY"
  uri                     = "https://${var.apis[each.value.api].host}/${var.api_base_path}/${each.value.name}/{proxy}"
  connection_type         = "VPC_LINK"
  connection_id           = aws_api_gateway_vpc_link.this[each.value.api].id
  request_parameters      = { "integration.request.path.proxy" = "method.request.path.proxy" }

  tls_config {
    insecure_skip_verification = var.insecure_skip_verification
  }
}

# /<open_base_path>/<name>: no Cognito. For callers that cannot present a token, such as the Stripe webhook;
# the service must verify the caller itself (Stripe signature).
resource "aws_api_gateway_resource" "open_base" {
  for_each    = local.apis_with_open
  rest_api_id = aws_api_gateway_rest_api.this[each.key].id
  parent_id   = aws_api_gateway_rest_api.this[each.key].root_resource_id
  path_part   = var.open_base_path
}

resource "aws_api_gateway_resource" "open" {
  for_each    = local.open_routes
  rest_api_id = aws_api_gateway_rest_api.this[each.value.api].id
  parent_id   = aws_api_gateway_resource.open_base[each.value.api].id
  path_part   = each.value.name
}

resource "aws_api_gateway_method" "open" {
  for_each      = local.open_routes
  rest_api_id   = aws_api_gateway_rest_api.this[each.value.api].id
  resource_id   = aws_api_gateway_resource.open[each.key].id
  http_method   = "POST"
  authorization = "NONE"
}

resource "aws_api_gateway_integration" "open" {
  for_each                = local.open_routes
  rest_api_id             = aws_api_gateway_rest_api.this[each.value.api].id
  resource_id             = aws_api_gateway_resource.open[each.key].id
  http_method             = aws_api_gateway_method.open[each.key].http_method
  type                    = "HTTP_PROXY"
  integration_http_method = "POST"
  uri                     = "https://${var.apis[each.value.api].host}/${var.open_base_path}/${each.value.name}"
  connection_type         = "VPC_LINK"
  connection_id           = aws_api_gateway_vpc_link.this[each.value.api].id

  tls_config {
    insecure_skip_verification = var.insecure_skip_verification
  }
}
