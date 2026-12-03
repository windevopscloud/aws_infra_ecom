resource "aws_iam_role" "tools" {
  name = "ecom-tools-${var.environment}-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "ec2.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })

  tags = var.tags
}

resource "aws_iam_role_policy_attachment" "tools_ssm" {
  role       = aws_iam_role.tools.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_role_policy" "tools_cluster" {
  name = "ecom-tools-cluster-access"
  role = aws_iam_role.tools.name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["eks:DescribeCluster", "eks:ListClusters"]
        Resource = "*"
      },
      {
        # deploy scripts read app / datastore secrets (ecom/<env>/...) and the RDS master secret
        Effect = "Allow"
        Action = ["secretsmanager:GetSecretValue"]
        Resource = [
          "arn:aws:secretsmanager:${var.aws_region}:${data.aws_caller_identity.current.account_id}:secret:ecom/${var.environment}/*",
          "arn:aws:secretsmanager:${var.aws_region}:${data.aws_caller_identity.current.account_id}:secret:rds!db-*",
        ]
      }
    ]
  })
}

resource "aws_iam_role_policy" "tools_bundles" {
  name = "bundles-read"
  role = aws_iam_role.tools.name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["s3:GetObject"]
      Resource = "${aws_s3_bucket.bundles.arn}/releases/*"
    }]
  })
}

resource "aws_iam_instance_profile" "tools" {
  name_prefix = "ecom-tools-profile-"
  role        = aws_iam_role.tools.name
}

# Cluster access through an EKS access entry (the cluster uses API auth mode, no aws-auth map)
resource "aws_eks_access_entry" "tools" {
  cluster_name  = var.cluster_name
  principal_arn = aws_iam_role.tools.arn
  type          = "STANDARD"
}

resource "aws_eks_access_policy_association" "tools" {
  cluster_name  = var.cluster_name
  principal_arn = aws_iam_role.tools.arn
  policy_arn    = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"

  access_scope {
    type = "cluster"
  }

  depends_on = [aws_eks_access_entry.tools]
}

# Runner: upload bundles and send a shell command to the tools EC2 only
resource "aws_iam_role_policy" "runner_bundles" {
  name = "ecom-bundles-upload-and-trigger"
  role = data.aws_iam_role.runner.name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "UploadBundle"
        Effect   = "Allow"
        Action   = ["s3:PutObject"]
        Resource = "${aws_s3_bucket.bundles.arn}/releases/*"
      },
      {
        Sid      = "UseRunShellScriptDocument"
        Effect   = "Allow"
        Action   = "ssm:SendCommand"
        Resource = "arn:aws:ssm:${var.aws_region}::document/AWS-RunShellScript"
      },
      {
        Sid      = "OnToolsInstanceOnly"
        Effect   = "Allow"
        Action   = "ssm:SendCommand"
        Resource = "arn:aws:ec2:${var.aws_region}:${data.aws_caller_identity.current.account_id}:instance/*"
        Condition = {
          StringEquals = { "ssm:resourceTag/Name" = "ecom_tools-${var.environment}" }
        }
      },
      {
        Sid      = "ReadCommandResult"
        Effect   = "Allow"
        Action   = ["ssm:GetCommandInvocation", "ssm:ListCommandInvocations"]
        Resource = "*"
      }
    ]
  })
}
