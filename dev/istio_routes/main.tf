# Gateway (host, TLS secret), routes to the services and optional smoke-test routes for each Istio ingress gateway.
# Local Helm chart, so no CRD has to exist at plan time.
resource "helm_release" "routing" {
  for_each = var.gateways

  name      = "${each.value.release_name}-routing"
  namespace = var.gateway_namespaces[each.key]
  chart     = "${path.module}/charts/routing"
  wait      = true
  timeout   = var.helm_timeout

  values = [yamlencode({
    name           = "${each.value.release_name}-gw"
    namespace      = var.gateway_namespaces[each.key]
    selectorLabel  = var.selector_label
    selectorValue  = each.value.release_name
    host           = each.value.host
    port           = var.target_port
    portName       = var.port_name
    credentialName = var.tls_secret_names[each.key]
    tlsMode        = var.tls_mode
    smokeRoutes    = lookup(var.smoke_routes, each.key, [])
    serviceRoutes  = lookup(var.service_routes, each.key, [])
  })]
}
