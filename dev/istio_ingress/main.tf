resource "terraform_data" "prerequisites" {
  input = var.prerequisites_id
}

data "aws_caller_identity" "current" {}

# Fails at plan when the certificate secret does not exist yet (run the import-acm-cert workflow first)
data "aws_secretsmanager_secret" "tls" {
  name = var.tls_secret_name
}

locals {
  oidc_host = replace(var.oidc_provider_url, "https://", "")
}

resource "kubernetes_namespace_v1" "gw" {
  for_each = var.gateways

  metadata {
    name        = each.value.namespace
    annotations = { "ecom/after-istiod" = var.istiod_id } # ordering only
  }
}

# One role per Istio ingress gateway: it may read only the wildcard certificate secret
data "aws_iam_policy_document" "gw_trust" {
  for_each = var.gateways

  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]
    principals {
      type        = "Federated"
      identifiers = [var.oidc_provider_arn]
    }
    condition {
      test     = "StringEquals"
      variable = "${local.oidc_host}:sub"
      values   = ["system:serviceaccount:${each.value.namespace}:${each.value.release_name}"]
    }
    condition {
      test     = "StringEquals"
      variable = "${local.oidc_host}:aud"
      values   = ["sts.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "gw" {
  for_each = var.gateways

  name               = "${var.cluster_name}-${each.value.release_name}-tls-role"
  assume_role_policy = data.aws_iam_policy_document.gw_trust[each.key].json
  tags               = var.tags
}

resource "aws_iam_role_policy" "gw_secret" {
  for_each = var.gateways

  name = "read-tls-secret"
  role = aws_iam_role.gw[each.key].id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["secretsmanager:GetSecretValue", "secretsmanager:DescribeSecret"]
      Resource = data.aws_secretsmanager_secret.tls.arn
    }]
  })
}

# SecretProviderClass through a local Helm chart, so no CRD has to exist at plan time (same approach as the Karpenter nodepools)
resource "helm_release" "spc" {
  for_each = var.gateways

  name            = "${each.value.release_name}-spc"
  namespace       = kubernetes_namespace_v1.gw[each.key].metadata[0].name
  chart           = "${path.module}/charts/spc"
  wait            = true
  cleanup_on_fail = true # a failed first install is removed, so the next run does not stop on "cannot re-use a name"
  timeout         = var.helm_timeout

  values = [yamlencode({
    name           = "${each.value.release_name}-tls"
    namespace      = each.value.namespace
    region         = var.aws_region
    secretName     = var.tls_secret_name
    certificateKey = var.tls_json_certificate_key
    privateKeyKey  = var.tls_json_private_key_key
    k8sSecretName  = "${each.key}${var.tls_secret_suffix}"
  })]
}

# The NLB is created by the AWS Load Balancer Controller from the Service annotations.
# The pod mounts the CSI volume: that mount creates the Kubernetes TLS Secret <key><suffix> and keeps it in step with Secrets Manager
resource "helm_release" "gw" {
  for_each        = var.gateways
  name            = each.value.release_name
  namespace       = kubernetes_namespace_v1.gw[each.key].metadata[0].name
  repository      = var.chart_repository
  chart           = "gateway"
  version         = var.istio_version
  wait            = var.helm_wait
  cleanup_on_fail = true # a failed first install is removed, so the next run does not stop on "cannot re-use a name"
  timeout         = var.helm_timeout

  values = [yamlencode({
    autoscaling  = { enabled = false }
    replicaCount = var.replicas
    resources    = var.resources
    serviceAccount = {
      create      = true
      name        = each.value.release_name
      annotations = { "eks.amazonaws.com/role-arn" = aws_iam_role.gw[each.key].arn }
    }
    volumes = [{
      name = "tls-csi"
      csi = {
        driver           = "secrets-store.csi.k8s.io"
        readOnly         = true
        volumeAttributes = { secretProviderClass = "${each.value.release_name}-tls" }
      }
    }]
    volumeMounts = [{
      name      = "tls-csi"
      mountPath = var.tls_mount_path
      readOnly  = true
    }]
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

  depends_on = [helm_release.spc, aws_iam_role_policy.gw_secret, terraform_data.prerequisites]
}

# NLB traffic and health checks reach the Istio ingress gateway pods from the private subnets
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
  description       = "NLB traffic and health check to the Istio ingress gateway pods"
}
