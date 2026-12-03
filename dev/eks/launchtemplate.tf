resource "aws_launch_template" "eks_nodes" {
  name_prefix   = "${var.eks_cluster_name}-lt"
  instance_type = var.lt_instance_types[0]
  key_name      = var.lt_key_name

  network_interfaces {
    associate_public_ip_address = false
    security_groups             = [aws_security_group.eks_nodes_sg.id]
  }

  block_device_mappings {
    device_name = "/dev/xvda"

    ebs {
      volume_size           = var.lt_disk_size
      volume_type           = "gp3"
      delete_on_termination = true
      encrypted             = true
    }
  }

  # IMDSv2 only
  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 2
  }

  tag_specifications {
    resource_type = "instance"
    tags          = merge(var.tags, { Name = "${var.eks_cluster_name}-node" })
  }

  tag_specifications {
    resource_type = "volume"
    tags          = merge(var.tags, { Name = "${var.eks_cluster_name}-node-volume" })
  }

  lifecycle {
    create_before_destroy = true
  }
}
