resource "kubernetes_namespace_v1" "gw" {
  for_each = var.gateways

  metadata {
    name        = each.value.namespace
    annotations = { "ecom/after-istiod" = var.istiod_id } # ordering only
  }
}

# Dev certificate (self-signed), terminated at the gateway. Replace with a real certificate later.
resource "tls_private_key" "gw" {
  for_each  = var.gateways
  algorithm = "RSA"
  rsa_bits  = var.tls_rsa_bits
}

resource "tls_self_signed_cert" "gw" {
  for_each              = var.gateways
  private_key_pem       = tls_private_key.gw[each.key].private_key_pem
  dns_names             = [each.value.host]
  validity_period_hours = var.tls_validity_hours
  allowed_uses          = ["key_encipherment", "digital_signature", "server_auth"]

  subject {
    common_name = each.value.host
  }
}

resource "kubernetes_secret_v1" "gw_tls" {
  for_each = var.gateways

  metadata {
    name      = "${each.key}-tls"
    namespace = kubernetes_namespace_v1.gw[each.key].metadata[0].name
  }

  type = "kubernetes.io/tls"

  data = {
    "tls.crt" = tls_self_signed_cert.gw[each.key].cert_pem
    "tls.key" = tls_private_key.gw[each.key].private_key_pem
  }
}

# The NLB is created by the AWS Load Balancer Controller from the Service annotations
resource "helm_release" "gw" {
  for_each   = var.gateways
  name       = each.value.release_name
  namespace  = kubernetes_namespace_v1.gw[each.key].metadata[0].name
  repository = var.chart_repository
  chart      = "gateway"
  version    = var.istio_version
  wait       = var.helm_wait
  timeout    = var.helm_timeout

  values = [yamlencode({
    autoscaling  = { enabled = false }
    replicaCount = var.replicas
    resources    = var.resources
    service = {
      type = "LoadBalancer"
      annotations = {
        "service.beta.kubernetes.io/aws-load-balancer-type"                              = "external"
        "service.beta.kubernetes.io/aws-load-balancer-nlb-target-type"                   = "ip"
        "service.beta.kubernetes.io/aws-load-balancer-scheme"                            = "internal"
        "service.beta.kubernetes.io/aws-load-balancer-name"                              = each.value.nlb_name
        "service.beta.kubernetes.io/aws-load-balancer-subnets"                           = join(",", var.private_subnet_ids)
        "service.beta.kubernetes.io/aws-load-balancer-cross-zone-load-balancing-enabled" = "true"
        "service.beta.kubernetes.io/aws-load-balancer-healthcheck-protocol"              = "http"
        "service.beta.kubernetes.io/aws-load-balancer-healthcheck-port"                  = tostring(var.health_check_port)
        "service.beta.kubernetes.io/aws-load-balancer-healthcheck-path"                  = var.health_check_path
      }
      ports = [{ name = "https", port = var.service_port, targetPort = var.target_port, protocol = "TCP" }]
    }
  })]

  depends_on = [kubernetes_secret_v1.gw_tls]
}

# NLB traffic and health checks reach the gateway pods from the private subnets
data "aws_subnet" "private" {
  for_each = toset(var.private_subnet_ids)
  id       = each.value
}

resource "aws_security_group_rule" "nlb_to_gateway" {
  for_each = toset([tostring(var.target_port), tostring(var.health_check_port)])

  type              = "ingress"
  protocol          = "tcp"
  from_port         = tonumber(each.value)
  to_port           = tonumber(each.value)
  cidr_blocks       = [for s in data.aws_subnet.private : s.cidr_block]
  security_group_id = var.node_security_group_id
  description       = "NLB traffic and health check to the Istio gateway pods"
}
