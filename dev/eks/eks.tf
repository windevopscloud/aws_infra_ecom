# Secrets stored in the cluster are encrypted with this key
resource "aws_kms_key" "eks_secrets" {
  description             = "${var.eks_cluster_name} secrets encryption"
  enable_key_rotation     = true
  deletion_window_in_days = 7

  tags = var.tags
}

resource "aws_kms_alias" "eks_secrets" {
  name          = "alias/${var.eks_cluster_name}-secrets"
  target_key_id = aws_kms_key.eks_secrets.key_id
}

resource "aws_eks_cluster" "this" {
  name                      = var.eks_cluster_name
  version                   = var.eks_version
  role_arn                  = aws_iam_role.eks_cluster.arn
  enabled_cluster_log_types = ["api", "audit", "authenticator"]

  vpc_config {
    subnet_ids              = var.private_subnets
    endpoint_private_access = true  # Only reachable inside the VPC
    endpoint_public_access  = false # No internet access to the API server
    security_group_ids      = [aws_security_group.eks_cluster_sg.id]
  }

  # Access entries only, no aws-auth ConfigMap. The identity that creates the cluster is admin.
  access_config {
    authentication_mode                         = "API"
    bootstrap_cluster_creator_admin_permissions = true
  }

  encryption_config {
    resources = ["secrets"]

    provider {
      key_arn = aws_kms_key.eks_secrets.arn
    }
  }

  # Stay on standard support: no extended support surcharge, so upgrades are on our schedule
  upgrade_policy {
    support_type = "STANDARD"
  }

  tags = var.tags

  depends_on = [
    aws_iam_role_policy_attachment.eks_cluster_policy,
    aws_iam_role_policy.eks_cluster_kms
  ]
}

resource "aws_eks_node_group" "this" {
  cluster_name    = aws_eks_cluster.this.name
  node_group_name = "${var.eks_cluster_name}-nodegroup"
  node_role_arn   = aws_iam_role.eks_nodes.arn
  subnet_ids      = var.private_subnets
  ami_type        = "AL2023_x86_64_STANDARD"

  scaling_config {
    desired_size = var.lt_desired_size
    max_size     = var.lt_max_size
    min_size     = var.lt_min_size
  }

  launch_template {
    id      = aws_launch_template.eks_nodes.id
    version = aws_launch_template.eks_nodes.latest_version
  }

  update_config {
    max_unavailable = 1
  }

  # Karpenter changes the node count at run time; do not let a later apply reset it
  lifecycle {
    ignore_changes = [scaling_config[0].desired_size]
  }

  tags = var.tags

  depends_on = [
    aws_iam_role_policy_attachment.eks_worker_node,
    aws_iam_role_policy_attachment.eks_cni,
    aws_iam_role_policy_attachment.ecr_readonly,
    aws_iam_role_policy_attachment.ssm_managed_instance
  ]
}

# The runner EC2 deploys with kubectl and helm, so it gets cluster admin
resource "aws_eks_access_entry" "runner" {
  cluster_name  = aws_eks_cluster.this.name
  principal_arn = data.aws_iam_role.runner.arn
  type          = "STANDARD"
}

resource "aws_eks_access_policy_association" "runner" {
  cluster_name  = aws_eks_cluster.this.name
  principal_arn = data.aws_iam_role.runner.arn
  policy_arn    = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"

  access_scope {
    type = "cluster"
  }

  depends_on = [aws_eks_access_entry.runner]
}

# EKS creates the control plane log group itself and keeps its logs forever. Set how long they stay.
# A CLI call and not an aws_cloudwatch_log_group resource: the group already exists after every cluster create, so a resource would fail with "already exists".
resource "terraform_data" "log_retention" {
  triggers_replace = [aws_eks_cluster.this.arn, var.log_retention_days]

  provisioner "local-exec" {
    command = "for i in 1 2 3 4 5 6; do aws logs put-retention-policy --region ${var.aws_region} --log-group-name /aws/eks/${aws_eks_cluster.this.name}/cluster --retention-in-days ${var.log_retention_days} && exit 0; sleep 10; done; exit 1"
  }
}
