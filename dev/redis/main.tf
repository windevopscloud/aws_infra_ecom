resource "aws_elasticache_subnet_group" "this" {
  name       = "${var.config.replication_group_id}-subnets"
  subnet_ids = var.subnet_ids
  tags       = var.tags
}

resource "aws_security_group" "this" {
  name        = "${var.config.replication_group_id}-redis"
  description = "Redis from the EKS nodes"
  vpc_id      = var.vpc_id
  tags        = merge(var.tags, { Name = "${var.config.replication_group_id}-redis" })
}

resource "aws_vpc_security_group_ingress_rule" "from_clients" {
  for_each = var.allowed_security_groups

  security_group_id            = aws_security_group.this.id
  referenced_security_group_id = each.value
  ip_protocol                  = "tcp"
  from_port                    = var.config.port
  to_port                      = var.config.port
  description                  = "Redis from ${each.key}"
}

# The node security group only allows listed outbound traffic, so it needs a matching egress rule to reach Redis
resource "aws_vpc_security_group_egress_rule" "to_redis" {
  for_each = var.allowed_security_groups

  security_group_id            = each.value
  referenced_security_group_id = aws_security_group.this.id
  ip_protocol                  = "tcp"
  from_port                    = var.config.port
  to_port                      = var.config.port
  description                  = "Redis from ${each.key}"
}

# AUTH token: ElastiCache only accepts one when TLS is on; letters and digits keep it safe in URLs and env vars
resource "random_password" "auth" {
  length  = var.config.auth_token_length
  special = false
}

resource "aws_elasticache_replication_group" "this" {
  replication_group_id = var.config.replication_group_id
  description          = var.config.description

  engine               = var.config.engine
  engine_version       = var.config.engine_version
  parameter_group_name = var.config.parameter_group_name
  node_type            = var.config.node_type
  num_cache_clusters   = var.config.num_cache_clusters
  port                 = var.config.port

  subnet_group_name  = aws_elasticache_subnet_group.this.name
  security_group_ids = [aws_security_group.this.id]

  transit_encryption_enabled = var.config.transit_encryption_enabled
  at_rest_encryption_enabled = var.config.at_rest_encryption_enabled
  auth_token                 = var.config.transit_encryption_enabled ? random_password.auth.result : null

  automatic_failover_enabled = var.config.automatic_failover_enabled
  multi_az_enabled           = var.config.multi_az_enabled
  snapshot_retention_limit   = var.config.snapshot_retention_days
  apply_immediately          = var.config.apply_immediately
  auto_minor_version_upgrade = var.config.auto_minor_upgrade

  tags = var.tags
}

# Connection details for the services (host, port, token)
resource "aws_secretsmanager_secret" "this" {
  name                    = var.config.secret_name
  recovery_window_in_days = var.config.secret_recovery_days
  tags                    = var.tags
}

resource "aws_secretsmanager_secret_version" "this" {
  secret_id = aws_secretsmanager_secret.this.id
  secret_string = jsonencode({
    host       = aws_elasticache_replication_group.this.primary_endpoint_address
    port       = var.config.port
    auth_token = random_password.auth.result
    tls        = var.config.transit_encryption_enabled
  })
}
