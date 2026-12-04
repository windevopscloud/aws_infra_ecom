variable "environment" {
  type = string
}

variable "vpc_id" {
  type = string
}

variable "subnet_ids" {
  type        = list(string)
  description = "Private subnets"
}

variable "allowed_security_groups" {
  type        = map(string)
  description = "Security groups allowed to connect, name => id; keys must be static (the EKS node security group, which Karpenter nodes share)"
}

variable "config" {
  type = object({
    replication_group_id       = string
    description                = string
    engine                     = string
    engine_version             = string
    parameter_group_name       = string
    node_type                  = string
    num_cache_clusters         = number
    port                       = number
    transit_encryption_enabled = bool
    at_rest_encryption_enabled = bool
    auth_token_length          = number
    secret_name                = string
    secret_recovery_days       = number
    automatic_failover_enabled = bool
    multi_az_enabled           = bool
    snapshot_retention_days    = number
    apply_immediately          = bool
    auto_minor_upgrade         = bool
  })
  description = "ElastiCache Redis replication group. TLS is on and a generated AUTH token is kept in Secrets Manager"
}

variable "tags" {
  type = map(string)
}
