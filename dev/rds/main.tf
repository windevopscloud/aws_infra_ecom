resource "aws_db_subnet_group" "this" {
  name       = "${var.config.identifier}-subnets"
  subnet_ids = var.subnet_ids
  tags       = var.tags
}

resource "aws_security_group" "this" {
  name        = "${var.config.identifier}-rds"
  description = "PostgreSQL from the EKS nodes"
  vpc_id      = var.vpc_id
  tags        = merge(var.tags, { Name = "${var.config.identifier}-rds" })
}

resource "aws_vpc_security_group_ingress_rule" "from_clients" {
  for_each = toset(var.allowed_security_group_ids)

  security_group_id            = aws_security_group.this.id
  referenced_security_group_id = each.value
  ip_protocol                  = "tcp"
  from_port                    = var.config.port
  to_port                      = var.config.port
  description                  = "PostgreSQL from ${each.value}"
}

resource "aws_db_parameter_group" "this" {
  name_prefix = "${var.config.identifier}-"
  family      = var.config.parameter_group_family
  tags        = var.tags

  # TLS is required: plain connections are refused
  dynamic "parameter" {
    for_each = merge(var.config.force_ssl ? { "rds.force_ssl" = "1" } : {}, var.config.parameters)
    content {
      name         = parameter.key
      value        = parameter.value
      apply_method = "immediate"
    }
  }

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_db_instance" "this" {
  identifier     = var.config.identifier
  engine         = var.config.engine
  engine_version = var.config.engine_version
  instance_class = var.config.instance_class

  allocated_storage     = var.config.allocated_storage
  max_allocated_storage = var.config.max_allocated_storage
  storage_type          = var.config.storage_type
  storage_encrypted     = var.config.storage_encrypted

  db_name  = var.config.db_name
  username = var.config.master_username
  port     = var.config.port

  # RDS creates the master password and keeps it in Secrets Manager (no password in Terraform or state)
  manage_master_user_password = var.config.manage_master_password

  db_subnet_group_name   = aws_db_subnet_group.this.name
  vpc_security_group_ids = [aws_security_group.this.id]
  parameter_group_name   = aws_db_parameter_group.this.name
  publicly_accessible    = var.config.publicly_accessible
  multi_az               = var.config.multi_az
  ca_cert_identifier     = var.config.ca_cert_identifier

  backup_retention_period    = var.config.backup_retention_days
  deletion_protection        = var.config.deletion_protection
  skip_final_snapshot        = var.config.skip_final_snapshot
  final_snapshot_identifier  = var.config.skip_final_snapshot ? null : "${var.config.identifier}-final"
  apply_immediately          = var.config.apply_immediately
  auto_minor_version_upgrade = var.config.auto_minor_upgrade
  copy_tags_to_snapshot      = var.config.copy_tags_to_snapshot

  tags = var.tags
}
