resource "aws_eks_addon" "coredns" {
  cluster_name                = aws_eks_cluster.this.name
  addon_name                  = "coredns"
  addon_version               = var.eks_addon_coredns
  resolve_conflicts_on_create = "OVERWRITE"
  resolve_conflicts_on_update = "OVERWRITE"

  depends_on = [aws_eks_node_group.this]
}

resource "aws_eks_addon" "kube_proxy" {
  cluster_name                = aws_eks_cluster.this.name
  addon_name                  = "kube-proxy"
  addon_version               = var.eks_addon_kube_proxy
  resolve_conflicts_on_create = "OVERWRITE"
  resolve_conflicts_on_update = "OVERWRITE"

  depends_on = [aws_eks_node_group.this]
}

resource "aws_eks_addon" "vpc_cni" {
  cluster_name                = aws_eks_cluster.this.name
  addon_name                  = "vpc-cni"
  addon_version               = var.eks_addon_vpc_cni
  resolve_conflicts_on_create = "OVERWRITE"
  resolve_conflicts_on_update = "OVERWRITE"

  # NetworkPolicy objects (the ecom services' chart) are only enforced when this is on
  configuration_values = var.vpc_cni_network_policy ? jsonencode({ enableNetworkPolicy = "true" }) : null

  depends_on = [aws_eks_node_group.this]
}

resource "aws_eks_addon" "ebs_csi_driver" {
  cluster_name             = aws_eks_cluster.this.name
  addon_name               = "aws-ebs-csi-driver"
  addon_version            = var.eks_addon_ebs_csi_driver
  service_account_role_arn = aws_iam_role.ebs_csi_driver.arn

  depends_on = [aws_eks_node_group.this]
}

resource "aws_eks_addon" "secrets_store_csi_provider" {
  cluster_name  = aws_eks_cluster.this.name
  addon_name    = "aws-secrets-store-csi-driver-provider"
  addon_version = var.eks_addon_secrets_store_csi

  # syncSecret: lets a SecretProviderClass create Kubernetes Secrets (the Istio ingress gateway certificate)
  # rotation: refreshes mounted files and synced Secrets after Secrets Manager changes
  configuration_values = jsonencode({
    "secrets-store-csi-driver" = {
      syncSecret = {
        enabled = var.secrets_store_csi_sync_secret
      }
      enableSecretRotation = var.secrets_store_csi_rotation_enabled
      rotationPollInterval = var.secrets_store_csi_rotation_poll_interval
    }
  })

  depends_on = [aws_eks_node_group.this]
}

# metrics-server: CPU and memory metrics for the HPAs and kubectl top
resource "aws_eks_addon" "metrics_server" {
  cluster_name  = aws_eks_cluster.this.name
  addon_name    = "metrics-server"
  addon_version = var.eks_addon_metrics_server == "" ? null : var.eks_addon_metrics_server

  resolve_conflicts_on_create = "OVERWRITE"
  resolve_conflicts_on_update = "OVERWRITE"

  depends_on = [aws_eks_node_group.this]
}
