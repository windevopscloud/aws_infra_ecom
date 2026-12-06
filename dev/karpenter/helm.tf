# CRDs come from their own chart so their lifecycle is separate from the controller
resource "helm_release" "crd" {
  name            = "karpenter-crd"
  namespace       = var.namespace
  repository      = var.chart_repository
  chart           = "karpenter-crd"
  version         = var.karpenter_version
  wait            = true
  cleanup_on_fail = true # a failed first install is removed, so the next run does not stop on "cannot re-use a name"
  timeout         = var.helm_timeout
}

# The chart default keeps the controller off nodes that Karpenter created,
# so it always runs on the managed nodes.
resource "helm_release" "karpenter" {
  name            = "karpenter"
  namespace       = var.namespace
  repository      = var.chart_repository
  chart           = "karpenter"
  version         = var.karpenter_version
  skip_crds       = true
  wait            = true
  cleanup_on_fail = true # a failed first install is removed, so the next run does not stop on "cannot re-use a name"
  timeout         = var.helm_timeout

  values = [yamlencode({
    replicas = var.replicas

    serviceAccount = {
      create      = true
      name        = var.service_account_name
      annotations = { "eks.amazonaws.com/role-arn" = aws_iam_role.controller.arn }
    }

    controller = {
      image = {
        repository = "${local.account_id}.dkr.ecr.${var.aws_region}.amazonaws.com/${var.karpenter_image_repository_name}"
        tag        = var.karpenter_image_tag
        digest     = ""
      }
      resources = var.controller_resources
    }

    settings = {
      clusterName       = var.cluster_name
      clusterEndpoint   = var.cluster_endpoint
      interruptionQueue = aws_sqs_queue.interruption.name
      isolatedVPC       = var.isolated_vpc
    }
  })]

  depends_on = [
    helm_release.crd,
    aws_iam_role_policy.controller,
    aws_sqs_queue_policy.interruption,
    aws_cloudwatch_event_target.interruption
  ]
}

# One EC2NodeClass (how nodes are built) and NodePool (what and how many) per entry in var.nodepools,
# shipped as a small local chart so no CRD has to exist at plan time.
resource "helm_release" "nodepool" {
  for_each = var.nodepools

  name            = "karpenter-nodepool-${each.key}"
  namespace       = var.namespace
  chart           = "${path.module}/charts/nodepool"
  wait            = true # on destroy, waits for Karpenter to drain and terminate its nodes before the controller goes
  cleanup_on_fail = true # a failed first install is removed, so the next run does not stop on "cannot re-use a name"
  timeout         = var.helm_timeout

  values = [yamlencode({
    name                = each.key
    amiAlias            = var.ami_alias
    imdsHopLimit        = var.imds_hop_limit
    instanceProfile     = aws_iam_instance_profile.node.name
    subnetIds           = var.subnet_ids
    securityGroupIds    = [var.node_security_group_id]
    instanceTypes       = each.value.instance_types
    capacityTypes       = each.value.capacity_types
    cpuLimit            = each.value.cpu_limit
    consolidationPolicy = each.value.consolidation_policy
    consolidateAfter    = each.value.consolidate_after
    volumeSize          = var.node_volume_size
    expireAfter         = each.value.expire_after
    labels              = each.value.labels
    taints              = each.value.taints
    tags                = merge(var.tags, { Name = "${var.cluster_name}-karpenter-${each.key}" })
  })]

  depends_on = [helm_release.karpenter]
}

# The two pools were separate resources before; keep their state
moved {
  from = helm_release.nodepool_general
  to   = helm_release.nodepool["general"]
}

moved {
  from = helm_release.nodepool_stable
  to   = helm_release.nodepool["stable"]
}
