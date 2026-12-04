variable "environment" {
  type = string
}

variable "vpc_id" {
  type = string
}

variable "subnet_ids" {
  type        = list(string)
  description = "Private subnets in at least two Availability Zones"
}

variable "allowed_security_groups" {
  type        = map(string)
  description = "Security groups allowed to connect, name => id; keys must be static (the EKS node security group, which Karpenter nodes share)"
}

variable "config" {
  type = object({
    identifier             = string
    engine                 = string
    storage_encrypted      = bool
    publicly_accessible    = bool
    manage_master_password = bool
    copy_tags_to_snapshot  = bool
    engine_version         = string
    parameter_group_family = string
    instance_class         = string
    allocated_storage      = number
    max_allocated_storage  = number
    storage_type           = string
    multi_az               = bool
    db_name                = string
    master_username        = string
    port                   = number
    ca_cert_identifier     = string
    force_ssl              = bool
    backup_retention_days  = number
    deletion_protection    = bool
    skip_final_snapshot    = bool
    apply_immediately      = bool
    auto_minor_upgrade     = bool
    parameters             = map(string)
  })
  description = "RDS PostgreSQL instance. The master password is created and stored in Secrets Manager by RDS"
}

variable "access" {
  type = object({
    secret_prefix        = string
    password_length      = number
    secret_recovery_days = number
    ssl_mode             = string
    ssl_root_cert        = string
  })
  description = "Naming and password settings for the per-service logins (secrets only; the dbinit job creates the roles and databases)"
}

variable "users" {
  type = map(object({
    database = string
  }))
  description = "One login per service (same name as the service) and its own database"
}

variable "tags" {
  type = map(string)
}
