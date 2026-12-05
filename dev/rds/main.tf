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
  for_each = var.allowed_security_groups

  security_group_id            = aws_security_group.this.id
  referenced_security_group_id = each.value
  ip_protocol                  = "tcp"
  from_port                    = var.config.port
  to_port                      = var.config.port
  description                  = "PostgreSQL from ${each.key}"
}

# The node security group only allows listed outbound traffic, so it needs a matching egress rule to reach PostgreSQL
resource "aws_vpc_security_group_egress_rule" "to_postgresql" {
  for_each = var.allowed_security_groups

  security_group_id            = each.value
  referenced_security_group_id = aws_security_group.this.id
  ip_protocol                  = "tcp"
  from_port                    = var.config.port
  to_port                      = var.config.port
  description                  = "PostgreSQL from ${each.key}"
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
      apply_method = parameter.key == "rds.force_ssl" ? "pending-reboot" : "immediate"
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

# ---- Per-service logins: secrets only; the dbinit job (ecom_app) creates the roles, databases and tables ----
resource "random_password" "user" {
  for_each = var.users

  length  = var.access.password_length
  special = false
}

resource "aws_secretsmanager_secret" "user" {
  for_each = var.users

  name                    = "${var.access.secret_prefix}/${each.key}"
  recovery_window_in_days = var.access.secret_recovery_days
  tags                    = var.tags
}

resource "aws_secretsmanager_secret_version" "user" {
  for_each = var.users

  secret_id = aws_secretsmanager_secret.user[each.key].id
  secret_string = jsonencode({
    username    = each.key
    password    = random_password.user[each.key].result
    host        = aws_db_instance.this.address
    port        = aws_db_instance.this.port
    dbname      = each.value.database
    sslmode     = var.access.ssl_mode
    sslrootcert = var.access.ssl_root_cert
  })
}

# Where the dbinit job finds the master login (only the dbinit role may read this and the master secret)
resource "aws_secretsmanager_secret" "init" {
  name                    = "${var.access.secret_prefix}/_init"
  recovery_window_in_days = var.access.secret_recovery_days
  tags                    = var.tags
}

resource "aws_secretsmanager_secret_version" "init" {
  secret_id = aws_secretsmanager_secret.init.id
  secret_string = jsonencode({
    host              = aws_db_instance.this.address
    port              = aws_db_instance.this.port
    dbname            = var.config.db_name
    master_username   = var.config.master_username
    master_secret_arn = try(aws_db_instance.this.master_user_secret[0].secret_arn, null)
    sslmode           = var.access.ssl_mode
    sslrootcert       = var.access.ssl_root_cert
  })
}
