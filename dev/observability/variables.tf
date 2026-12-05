variable "aws_region" {
  type = string
}

variable "namespace" {
  type = string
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

variable "stack" {
  type = object({
    release_name    = string
    helm_wait       = bool
    helm_timeout    = number
    pull_policy     = string
    scrape_interval = string
    node_selector   = map(string)
    tolerations = list(object({
      key      = string
      operator = string
      value    = string
      effect   = string
    }))
    # Images are mirrored into ECR as <registry>/<repository>:<tag> (mirror/images.json)
    prometheus = object({
      image        = object({ repository = string, tag = string })
      retention    = string
      storage_size = string
      resources = object({
        requests = map(string)
        limits   = map(string)
      })
    })
    kube_state_metrics = object({
      image = object({ repository = string, tag = string })
      resources = object({
        requests = map(string)
        limits   = map(string)
      })
    })
    node_exporter = object({
      image = object({ repository = string, tag = string })
      port  = number
      resources = object({
        requests = map(string)
        limits   = map(string)
      })
    })
    loki = object({
      image         = object({ repository = string, tag = string })
      retention     = string
      storage_size  = string
      node_selector = map(string)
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
    })
    tempo = object({
      image         = object({ repository = string, tag = string })
      retention     = string
      storage_size  = string
      node_selector = map(string)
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
    })
    alloy = object({
      image = object({ repository = string, tag = string })
      resources = object({
        requests = map(string)
        limits   = map(string)
      })
    })
    grafana = object({
      image = object({ repository = string, tag = string })
      resources = object({
        requests = map(string)
        limits   = map(string)
      })
      admin_user           = string
      root_url             = string
      password_length      = number
      secret_name          = string
      secret_recovery_days = number
    })
  })
  description = "Prometheus, kube-state-metrics, node-exporter and Grafana (metrics only), their ECR images and where they run"
}
