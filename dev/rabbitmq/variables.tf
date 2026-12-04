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
    chart_name       = string
    chart_version    = string
    replicas         = number
    resources = object({
      requests = map(string)
      limits   = map(string)
    })
    helm_wait             = bool
    helm_timeout          = number
    pull_policy           = string
    allow_insecure_images = bool
    # Images are mirrored into ECR as <registry>/<repository>:<tag> (mirror/images.json)
    cluster_operator   = object({ repository = string, tag = string })
    rabbitmq           = object({ repository = string, tag = string })
    credential_updater = object({ repository = string, tag = string })
  })
  description = "Cluster operator chart (Bitnami) and the ECR repositories and tags of its images; rabbitmq is the broker image used by the cluster"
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
    name          = string
    replicas      = number
    node_selector = map(string)
    tolerations = list(object({
      key      = string
      operator = string
      value    = string
      effect   = string
    }))
    spread_topology_key = string
    storage_size        = string
    resources = object({
      requests = map(string)
      limits   = map(string)
    })
    additional_config = string
    vhosts            = list(string)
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
    tags = list(string)
    permissions = list(object({
      vhost     = string
      configure = string
      write     = string
      read      = string
    }))
  }))
  description = "One user per service (and an admin for the management UI). Each gets a password in Secrets Manager under <secret_prefix>/<user>"
}
