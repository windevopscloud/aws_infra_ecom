variable "aws_region" {
  type = string
}

variable "namespace" {
  type = string
}

variable "operator" {
  type = object({
    release_name     = string
    chart_repository = string
    version          = string
    replicas         = number
    resources = object({
      requests = map(string)
      limits   = map(string)
    })
    helm_wait    = bool
    helm_timeout = number
  })
  description = "Strimzi cluster operator chart. version is also the image tag of strimzi/operator in ECR"
}

variable "storage_class" {
  type = object({
    create          = bool
    name            = string
    provisioner     = string
    volume_type     = string
    encrypted       = bool
    fs_type         = string
    reclaim_policy  = string
    binding_mode    = string
    allow_expansion = bool
  })
}

variable "cluster" {
  type = object({
    name           = string
    node_pool_name = string
    kafka_version  = string
    replicas       = number
    roles          = list(string)
    node_selector  = map(string)
    tolerations = list(object({
      key      = string
      operator = string
      value    = string
      effect   = string
    }))
    spread_topology_key  = string
    storage_size         = string
    storage_delete_claim = bool
    resources = object({
      requests = map(string)
      limits   = map(string)
    })
    jvm_options = map(string)
    config      = map(string)
    listener = object({
      name = string
      port = number
    })
    ca = object({
      validity_days = number
      renewal_days  = number
    })
    entity_operator_resources = object({
      requests = map(string)
      limits   = map(string)
    })
  })
}

variable "topics" {
  type = map(object({
    partitions = number
    replicas   = number
    config     = map(string)
  }))
}

variable "users" {
  type = map(object({
    acls = list(object({
      resource_type = string
      name          = string
      pattern_type  = string
      operations    = list(string)
    }))
  }))
  description = "One KafkaUser (TLS client certificate) per service, with its ACLs"
}
