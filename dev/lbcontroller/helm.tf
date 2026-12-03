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
  name       = "aws-load-balancer-controller"
  namespace  = "kube-system"
  repository = "https://aws.github.io/eks-charts"
  chart      = "aws-load-balancer-controller"
  version    = var.chart_version
  wait       = true
  timeout    = 600

  set = [
    { name = "clusterName", value = var.cluster_name },
    { name = "region", value = var.aws_region },
    { name = "vpcId", value = var.vpc_id },
    { name = "replicaCount", value = "1" },
    { name = "image.repository", value = "${data.aws_caller_identity.current.account_id}.dkr.ecr.${var.aws_region}.amazonaws.com/aws-load-balancer-controller" },
    { name = "image.tag", value = var.image_tag },
    { name = "serviceAccount.create", value = "true" },
    { name = "serviceAccount.name", value = "aws-load-balancer-controller" },
    { name = "serviceAccount.annotations.eks\\.amazonaws\\.com/role-arn", value = aws_iam_role.lbc.arn },
    # no VPC endpoint for these APIs, and they are not used here
    { name = "enableShield", value = "false" },
    { name = "enableWaf", value = "false" },
    { name = "enableWafv2", value = "false" },
  ]

  depends_on = [aws_iam_role_policy_attachment.lbc, aws_ec2_tag.internal_elb]
}
