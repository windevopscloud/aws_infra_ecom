# The node security group only allows the VPC endpoints, S3, DNS and NTP out. Pods that call the internet
# (Stripe, Cognito token calls, public AWS APIs without an endpoint) leave through the NAT gateway and need these rules.
resource "aws_security_group_rule" "egress" {
  for_each = var.rules

  type              = "egress"
  protocol          = each.value.protocol
  from_port         = each.value.port
  to_port           = each.value.port
  cidr_blocks       = each.value.cidrs
  security_group_id = var.node_security_group_id
  description       = each.value.description
}
