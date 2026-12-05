data "aws_caller_identity" "current" {}

# Internal load balancers (NLB for the API gateways) are placed in the subnets carrying this tag.
# The public subnets already carry kubernetes.io/role/elb from the VPC module.
resource "aws_ec2_tag" "internal_elb" {
  for_each = toset(var.private_subnet_ids)

  resource_id = each.value
  key         = "kubernetes.io/role/internal-elb"
  value       = "1"
}

resource "helm_release" "lbc" {
  name            = "aws-load-balancer-controller"
  namespace       = var.namespace
  repository      = var.chart_repository
  chart           = "aws-load-balancer-controller"
  version         = var.chart_version
  wait            = true
  cleanup_on_fail = true # a failed first install is removed, so the next run does not stop on "cannot re-use a name"
  timeout         = var.helm_timeout

  set = [
    { name = "clusterName", value = var.cluster_name },
    { name = "region", value = var.aws_region },
    { name = "vpcId", value = var.vpc_id },
    { name = "replicaCount", value = tostring(var.replicas) },
    { name = "image.repository", value = "${data.aws_caller_identity.current.account_id}.dkr.ecr.${var.aws_region}.amazonaws.com/${var.image_repository_name}" },
    { name = "image.tag", value = var.image_tag },
    { name = "serviceAccount.create", value = "true" },
    { name = "serviceAccount.name", value = var.service_account_name },
    { name = "serviceAccount.annotations.eks\\.amazonaws\\.com/role-arn", value = aws_iam_role.lbc.arn },
    { name = "enableShield", value = tostring(var.enable_shield) },
    { name = "enableWaf", value = tostring(var.enable_waf) },
    { name = "enableWafv2", value = tostring(var.enable_wafv2) },
  ]

  depends_on = [aws_iam_role_policy_attachment.lbc, aws_ec2_tag.internal_elb]
}
