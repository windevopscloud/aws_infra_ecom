# CRDs come from their own chart so their lifecycle is separate from the controller
resource "helm_release" "crd" {
  name       = "karpenter-crd"
  namespace  = "kube-system"
  repository = "oci://public.ecr.aws/karpenter"
  chart      = "karpenter-crd"
  version    = var.karpenter_version
  wait       = true
  timeout    = 600
}

# The chart default keeps the controller off nodes that Karpenter created,
# so it always runs on the 3 managed nodes.
resource "helm_release" "karpenter" {
  name       = "karpenter"
  namespace  = "kube-system"
  repository = "oci://public.ecr.aws/karpenter"
  chart      = "karpenter"
  version    = var.karpenter_version
  skip_crds  = true
  wait       = true
  timeout    = 600

  values = [yamlencode({
    replicas = 1

    serviceAccount = {
      create      = true
      name        = "karpenter"
      annotations = { "eks.amazonaws.com/role-arn" = aws_iam_role.controller.arn }
    }

    controller = {
      image = {
        repository = "${local.account_id}.dkr.ecr.${var.aws_region}.amazonaws.com/karpenter"
        tag        = var.karpenter_image_tag
        digest     = ""
      }
      resources = {
        requests = { cpu = "100m", memory = "256Mi" }
        limits   = { memory = "512Mi" }
      }
    }

    settings = {
      clusterName       = var.cluster_name
      clusterEndpoint   = var.cluster_endpoint
      interruptionQueue = aws_sqs_queue.interruption.name
      # no VPC endpoint exists for the pricing API, so do not call it
      isolatedVPC = true
    }
  })]

  depends_on = [
    helm_release.crd,
    aws_iam_role_policy.controller,
    aws_sqs_queue_policy.interruption,
    aws_cloudwatch_event_target.interruption
  ]
}

# general: apps and other stateless pods. Spot is picked first; on-demand is the fallback.
# No taint, so any pod without special settings lands here.
resource "helm_release" "nodepool_general" {
  name      = "karpenter-nodepool-general"
  namespace = "kube-system"
  chart     = "${path.module}/charts/nodepool"
  wait      = true # on destroy, waits for Karpenter to drain and terminate its nodes before the controller goes
  timeout   = 900

  values = [yamlencode({
    name                = "general"
    amiAlias            = "al2023@latest"
    instanceProfile     = aws_iam_instance_profile.node.name
    subnetIds           = var.subnet_ids
    securityGroupIds    = [var.node_security_group_id]
    instanceTypes       = var.general_instance_types
    capacityTypes       = var.general_capacity_types
    cpuLimit            = var.general_cpu_limit
    consolidationPolicy = "WhenEmptyOrUnderutilized"
    consolidateAfter    = var.consolidate_after
    volumeSize          = var.node_volume_size
    expireAfter         = "720h"
    labels              = { "node-pool" = "general" }
    taints              = []
    tags                = merge(var.tags, { Name = "${var.cluster_name}-karpenter-general" })
  })]

  depends_on = [helm_release.karpenter]
}

# stable: Cassandra, Kafka, RabbitMQ, Redis, Prometheus, Grafana, Loki. On-demand only.
# Tainted, so only pods that tolerate workload=stateful (and ask for node-pool=stable) land here.
resource "helm_release" "nodepool_stable" {
  name      = "karpenter-nodepool-stable"
  namespace = "kube-system"
  chart     = "${path.module}/charts/nodepool"
  wait      = true
  timeout   = 900

  values = [yamlencode({
    name             = "stable"
    amiAlias         = "al2023@latest"
    instanceProfile  = aws_iam_instance_profile.node.name
    subnetIds        = var.subnet_ids
    securityGroupIds = [var.node_security_group_id]
    instanceTypes    = var.stable_instance_types
    capacityTypes    = var.stable_capacity_types
    cpuLimit         = var.stable_cpu_limit
    # only remove a node when nothing runs on it; never shuffle stateful pods to save money
    consolidationPolicy = "WhenEmpty"
    consolidateAfter    = var.consolidate_after
    volumeSize          = var.node_volume_size
    expireAfter         = "720h"
    labels              = { "node-pool" = "stable" }
    taints              = [{ key = "workload", value = "stateful", effect = "NoSchedule" }]
    tags                = merge(var.tags, { Name = "${var.cluster_name}-karpenter-stable" })
  })]

  depends_on = [helm_release.karpenter]
}
