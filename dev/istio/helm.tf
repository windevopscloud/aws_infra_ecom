data "aws_caller_identity" "current" {}

locals {
  hub = "${data.aws_caller_identity.current.account_id}.dkr.ecr.${var.aws_region}.amazonaws.com"
}

resource "helm_release" "istio_base" {
  name             = "istio-base"
  namespace        = var.namespace
  create_namespace = true
  repository       = var.chart_repository
  chart            = "base"
  version          = var.istio_version
  wait             = true
  timeout          = var.helm_timeout
  cleanup_on_fail  = true # a failed first install is removed, so the next run does not stop on "cannot re-use a name"
}

# Istio is used for ingress only (no sidecars in the app namespaces). istiod still serves the gateways:
# it pushes their config and injects the proxy into the gateway pods.
resource "helm_release" "istiod" {
  name            = "istiod"
  namespace       = var.namespace
  repository      = var.chart_repository
  chart           = "istiod"
  version         = var.istio_version
  wait            = var.helm_wait
  timeout         = var.helm_timeout
  cleanup_on_fail = true # a failed first install is removed, so the next run does not stop on "cannot re-use a name"

  values = [yamlencode({
    global = {
      hub = local.hub
      tag = var.istio_version
    }
    pilot = {
      replicaCount     = var.replicas
      autoscaleEnabled = var.autoscale_enabled
      resources        = var.resources
    }
    meshConfig = {
      accessLogFile     = var.access_log_file
      accessLogEncoding = var.access_log_encoding
    }
  })]

  depends_on = [helm_release.istio_base]
}
