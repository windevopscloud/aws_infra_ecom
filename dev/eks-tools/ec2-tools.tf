resource "aws_instance" "tools" {
  ami                    = data.aws_ami.tools.id
  instance_type          = var.instance_type
  subnet_id              = var.private_subnets[0]
  vpc_security_group_ids = [aws_security_group.tools.id]
  iam_instance_profile   = aws_iam_instance_profile.tools.name

  metadata_options {
    http_tokens = "required"
  }

  root_block_device {
    volume_size = 20
    volume_type = "gp3"
    encrypted   = true
  }

  user_data = <<-EOT
    #!/bin/bash
    set -x
    mkdir -p /root/.kube
    aws eks update-kubeconfig --region ${var.aws_region} --name ${var.cluster_name} --kubeconfig /root/.kube/config
    kubectl --kubeconfig=/root/.kube/config cluster-info
  EOT

  user_data_replace_on_change = true

  tags = merge(var.tags, { Name = "ecom_tools-${var.environment}" })

  depends_on = [aws_eks_access_policy_association.tools]
}
