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
    chart_version    = string
    replicas         = number
    resources = object({
      requests = map(string)
      limits   = map(string)
    })
    helm_wait    = bool
    helm_timeout = number
    # Images are mirrored into ECR as <registry>/<image_path>/<name>:<version> (mirror/images.json)
    image_path  = string
    pull_policy = string
    operator = object({
      name    = string
      version = string
    })
    agent = object({
      name    = string
      version = string
    })
    version_upgrade_hook = object({
      name    = string
      version = string
    })
    readiness_probe = object({
      name    = string
      version = string
    })
    mongod = object({
      name       = string
      image_type = string
    })
  })
  description = "MongoDB Community Operator chart and the names and tags of the images in ECR"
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
    name            = string
    mongodb_version = string
    members         = number
    port            = number
    node_selector   = map(string)
    tolerations = list(object({
      key      = string
      operator = string
      value    = string
      effect   = string
    }))
    spread_topology_key = string
    data_volume_size    = string
    logs_volume_size    = string
    mongod_resources = object({
      requests = map(string)
      limits   = map(string)
    })
    agent_resources = object({
      requests = map(string)
      limits   = map(string)
    })
    init_resources = object({
      requests = map(string)
      limits   = map(string)
    })
    tls = object({
      rsa_bits         = number
      ca_valid_hours   = number
      cert_valid_hours = number
    })
    password_length      = number
    secret_prefix        = string
    secret_recovery_days = number
  })
}

variable "users" {
  type = map(object({
    auth_db = string
    roles = list(object({
      name = string
      db   = string
    }))
  }))
  description = "One SCRAM user per service (and an admin). Each gets a password in Secrets Manager under <secret_prefix>/<user>"
}
