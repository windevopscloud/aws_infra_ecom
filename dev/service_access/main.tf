# One IAM role per service, assumed by the pods of that service only (IRSA).
# Each role may read only the Secrets Manager secrets listed for that service.

data "aws_caller_identity" "current" {}

locals {
  oidc_host = replace(var.oidc_provider_url, "https://", "")
  account   = data.aws_caller_identity.current.account_id
}

data "aws_iam_policy_document" "trust" {
  for_each = var.services

  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]
    principals {
      type        = "Federated"
      identifiers = [var.oidc_provider_arn]
    }
    condition {
      test     = "StringEquals"
      variable = "${local.oidc_host}:sub"
      values   = ["system:serviceaccount:${var.namespace}:${each.key}"]
    }
    condition {
      test     = "StringEquals"
      variable = "${local.oidc_host}:aud"
      values   = ["sts.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "service" {
  for_each = var.services

  name               = "${var.cluster_name}-${each.key}"
  assume_role_policy = data.aws_iam_policy_document.trust[each.key].json
  tags               = var.tags
}

# Secrets Manager appends a random 6 character suffix to the secret name, hence the trailing -??????
resource "aws_iam_role_policy" "secrets" {
  for_each = { for k, v in var.services : k => v if length(v.secrets) > 0 }

  name = "read-own-secrets"
  role = aws_iam_role.service[each.key].id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["secretsmanager:GetSecretValue", "secretsmanager:DescribeSecret"]
      Resource = [for s in each.value.secrets : "arn:aws:secretsmanager:${var.aws_region}:${local.account}:secret:${s}-??????"]
    }]
  })
}
