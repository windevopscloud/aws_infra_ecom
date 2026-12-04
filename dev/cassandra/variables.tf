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
    helm_wait                  = bool
    helm_timeout               = number
    pull_policy                = string
    admission_webhooks         = bool
    disable_cert_manager_check = bool
    # Images are mirrored into ECR (mirror/images.json): the operator as <registry>/<operator_image.repository>:<tag>,
    # the others at the chart's own paths (k8ssandra/system-logger, datastax/cass-config-builder, k8ssandra/k8ssandra-client, k8ssandra/cass-management-api)
    operator_image   = object({ repository = string, tag = string })
    system_logger    = object({ tag = string })
    config_builder   = object({ tag = string })
    k8ssandra_client = object({ tag = string })
  })
  description = "cass-operator chart (K8ssandra) and the tags of its images in ECR. The webhooks need cert-manager, so they are off"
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
    datacenter     = string
    rack           = string
    server_version = string # image tag in ECR is <version>-ubi
    size           = number
    port           = number
    node_selector  = map(string)
    tolerations = list(object({
      key      = string
      operator = string
      value    = string
      effect   = string
    }))
    resources = object({
      requests = map(string)
      limits   = map(string)
    })
    data_volume_size  = string
    initial_heap_size = string
    max_heap_size     = string
    superuser_name    = string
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
    superuser = bool
  }))
  description = "One login per service. Each gets a password in Secrets Manager under <secret_prefix>/<user>. Grants on keyspaces are done later, when the services create theirs"
}
