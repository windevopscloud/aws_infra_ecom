variable "aws_region" {
  type = string
}

variable "environment" {
  type = string
}

variable "state_bucket_name" {
  type        = string
  description = "S3 bucket that holds the Terraform state (also read for the init_aws outputs)"
}

variable "eks_cluster_name" {
  type = string
}

variable "eks_version" {
  type        = string
  description = "Kubernetes version of the control plane"
}

variable "eks_addon_coredns" {
  type = string
}

variable "eks_addon_kube_proxy" {
  type = string
}

variable "eks_addon_vpc_cni" {
  type = string
}

variable "eks_addon_ebs_csi_driver" {
  type = string
}

variable "eks_addon_secrets_store_csi" {
  type = string
}

variable "eks_addon_metrics_server" {
  type        = string
  description = "metrics-server add-on version; empty = the default version AWS picks for this Kubernetes version"
}

variable "secrets_store_csi_sync_secret" {
  type = bool
}

variable "secrets_store_csi_rotation_enabled" {
  type = bool
}

variable "secrets_store_csi_rotation_poll_interval" {
  type = string
}

variable "lt_desired_size" {
  type = number
}

variable "lt_max_size" {
  type = number
}

variable "lt_min_size" {
  type = number
}

variable "lt_instance_types" {
  type = list(string)
}

variable "lt_disk_size" {
  type = number
}

variable "lt_key_name" {
  type    = string
  default = null
}

# ---- Karpenter ----
variable "karpenter_namespace" {
  type = string
}

variable "karpenter_service_account_name" {
  type = string
}

variable "karpenter_chart_repository" {
  type = string
}

variable "karpenter_version" {
  type        = string
  description = "Karpenter Helm chart version (exact). 1.9 or later is needed for Kubernetes 1.35"
}

variable "karpenter_image_repository_name" {
  type = string
}

variable "karpenter_image_tag" {
  type        = string
  description = "Karpenter controller image tag mirrored into private ECR (mirror/images.json); keep equal to the chart version"
}

variable "karpenter_replicas" {
  type = number
}

variable "karpenter_controller_resources" {
  type = object({
    requests = map(string)
    limits   = map(string)
  })
}

variable "karpenter_isolated_vpc" {
  type = bool
}

variable "karpenter_helm_timeout" {
  type = number
}

variable "karpenter_interruption_queue_retention_seconds" {
  type = number
}

variable "karpenter_ami_alias" {
  type = string
}

variable "karpenter_node_volume_size" {
  type = number
}

variable "karpenter_nodepools" {
  type = map(object({
    capacity_types       = list(string)
    instance_types       = list(string)
    cpu_limit            = number
    consolidation_policy = string
    consolidate_after    = string
    expire_after         = string
    labels               = optional(map(string), {})
    taints = optional(list(object({
      key    = string
      value  = string
      effect = string
    })), [])
  }))
}

# ---- AWS Load Balancer Controller ----
variable "lbc_namespace" {
  type = string
}

variable "lbc_service_account_name" {
  type = string
}

variable "lbc_chart_repository" {
  type = string
}

variable "lbc_chart_version" {
  type        = string
  description = "aws-load-balancer-controller Helm chart version (exact)"
}

variable "lbc_image_repository_name" {
  type = string
}

variable "lbc_image_tag" {
  type        = string
  description = "Controller image tag mirrored into private ECR (mirror/images.json)"
}

variable "lbc_replicas" {
  type = number
}

variable "lbc_enable_shield" {
  type = bool
}

variable "lbc_enable_waf" {
  type = bool
}

variable "lbc_enable_wafv2" {
  type = bool
}

variable "lbc_helm_timeout" {
  type = number
}

# ---- Istio ----
variable "istio_namespace" {
  type = string
}

variable "istio_chart_repository" {
  type = string
}

variable "istio_version" {
  type        = string
  description = "Istio chart version and image tag (exact); the pilot and proxyv2 images must be mirrored into ECR with this tag"
}

variable "istio_replicas" {
  type = number
}

variable "istio_autoscale_enabled" {
  type        = bool
  description = "istiod HorizontalPodAutoscaler; false keeps istio_replicas fixed"
}

variable "istio_resources" {
  type = object({
    requests = map(string)
    limits   = map(string)
  })
}

variable "istio_access_log_file" {
  type = string
}

variable "istio_access_log_encoding" {
  type = string
}

variable "istio_helm_wait" {
  type = bool
}

variable "istio_helm_timeout" {
  type = number
}

variable "istio_gateways" {
  type = map(object({
    namespace    = string
    release_name = string
    host         = string
    nlb_name     = string
  }))
}

variable "istio_gateway_replicas" {
  type = number
}

variable "istio_gateway_resources" {
  type = object({
    requests = map(string)
    limits   = map(string)
  })
}

variable "istio_gateway_service_port" {
  type = number
}

variable "istio_gateway_target_port" {
  type = number
}

variable "istio_gateway_health_check_port" {
  type = number
}

variable "istio_gateway_health_check_path" {
  type = string
}

variable "istio_gateway_tls_secret_name" {
  type        = string
  description = "Secrets Manager secret holding the wildcard certificate (written by the import-acm-cert workflow)"
}

variable "istio_gateway_tls_json_certificate_key" {
  type        = string
  description = "JSON key of the certificate chain PEM inside that secret"
}

variable "istio_gateway_tls_json_private_key_key" {
  type        = string
  description = "JSON key of the private key PEM inside that secret"
}

variable "istio_gateway_tls_secret_suffix" {
  type        = string
  description = "Kubernetes TLS Secret name is <gateway key><suffix>; Istio Gateway objects use it as credentialName"
}

variable "istio_gateway_tls_mount_path" {
  type        = string
  description = "Where the CSI volume is mounted in the Istio ingress gateway pod (this mount triggers the Secret sync)"
}

# ---- Node egress ----
variable "node_egress_rules" {
  type = map(object({
    protocol    = string
    port        = number
    cidrs       = list(string)
    description = string
  }))
}

# ---- Cognito ----
variable "cognito_ssm_prefix" {
  type = string
}

variable "cognito_secret_prefix" {
  type = string
}

variable "cognito_test_password_length" {
  type = number
}

variable "cognito_pools" {
  type = map(object({
    pool_name          = string
    resource_server_id = string
    scopes             = list(string)
    self_signup        = bool
    auth_domain        = string
    auth_cert_ssm      = string
    web_client = object({
      name          = string
      scopes        = list(string)
      callback_urls = list(string)
      logout_urls   = list(string)
      token_minutes = number
    })
    test_users = list(string)
    mfa        = optional(string, "OFF") # OFF, OPTIONAL or ON (authenticator app)
  }))
}

# ---- API Gateway ----
variable "apigw_apis" {
  type = map(object({
    pool           = string
    cert_ssm       = string
    private        = bool
    routes         = map(string)
    open_routes    = list(string)
    waf_rate_limit = optional(number)
    cors_origin    = optional(string)
    rate           = number
    burst          = number
  }))
  description = "Keys must match the keys of istio_gateways: the host and the NLB name are taken from there"
}

variable "apigw_api_base_path" {
  type = string
}

variable "apigw_open_base_path" {
  type = string
}

variable "apigw_stage_name" {
  type = string
}

variable "apigw_security_policy" {
  type = string
}

variable "apigw_endpoint_access_mode" {
  type = string
}

variable "apigw_private_api_ip_address_type" {
  type = string
}

variable "apigw_insecure_skip_verification" {
  type = bool
}

variable "apigw_nlb_wait_attempts" {
  type = number
}

variable "apigw_nlb_wait_interval_seconds" {
  type = number
}

variable "apigw_waf_managed_rule_group" {
  type = string
}

variable "istio_gateway_selector_label" {
  type = string
}

variable "istio_gateway_port_name" {
  type = string
}

variable "istio_gateway_tls_mode" {
  type = string
}

variable "istio_smoke_routes" {
  type = map(list(object({
    prefix = string
    status = number
    body   = string
  })))
}

variable "istio_service_routes" {
  type = map(list(object({
    prefix    = string
    service   = string
    namespace = string
    port      = number
    rewrite   = optional(string)
    authority = optional(string)
  })))
  description = "Path prefix to Kubernetes service per Istio ingress gateway key (ext, int); the prefixes match the API Gateway routes. rewrite replaces the matched prefix, authority replaces the Host header"
}

# ---- Kafka ----
variable "kafka_namespace" {
  type = string
}

variable "kafka_operator" {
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
}

variable "kafka_storage_class" {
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

variable "kafka_cluster" {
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

variable "kafka_topics" {
  type = map(object({
    partitions = number
    replicas   = number
    config     = map(string)
  }))
}

variable "kafka_users" {
  type = map(object({
    acls = list(object({
      resource_type = string
      name          = string
      pattern_type  = string
      operations    = list(string)
    }))
  }))
}

# ---- RDS ----
variable "rds_config" {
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
  description = "RDS PostgreSQL instance settings, see dev.tfvars"
}

# ---- Redis ----
variable "redis_config" {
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

# ---- MongoDB (in EKS) ----
variable "mongo_namespace" {
  type = string
}

variable "mongo_operator" {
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

variable "mongo_storage_class" {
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

variable "mongo_cluster" {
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

variable "mongo_users" {
  type = map(object({
    auth_db = string
    roles = list(object({
      name = string
      db   = string
    }))
  }))
  description = "One SCRAM user per service (and an admin). Each gets a password in Secrets Manager under <secret_prefix>/<user>"
}

# ---- RabbitMQ (in EKS) ----
variable "rabbitmq_namespace" {
  type = string
}

variable "rabbitmq_operator" {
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

variable "rabbitmq_storage_class" {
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

variable "rabbitmq_cluster" {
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

variable "rabbitmq_users" {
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

# ---- Cassandra (in EKS) ----
variable "cassandra_namespace" {
  type = string
}

variable "cassandra_operator" {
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

variable "cassandra_storage_class" {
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

variable "cassandra_cluster" {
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

variable "cassandra_users" {
  type = map(object({
    superuser = bool
  }))
  description = "One login per service. Each gets a password in Secrets Manager under <secret_prefix>/<user>. Grants on keyspaces are done later, when the services create theirs"
}

variable "service_access_namespace" {
  description = "Kubernetes namespace of the ecom services (service accounts are named after the services)"
  type        = string
}

variable "service_access" {
  description = "Per service: Secrets Manager secret names its pods may read"
  type = map(object({
    secrets = list(string)
  }))
}

variable "postgres_access" {
  description = "Secret naming and password settings for the per-service Postgres logins (used by the rds module)"
  type = object({
    secret_prefix        = string
    password_length      = number
    secret_recovery_days = number
    ssl_mode             = string
    ssl_root_cert        = string
  })
}

variable "postgres_users" {
  description = "Postgres login (same name as the service) and its database"
  type = map(object({
    database = string
  }))
}

# ---- Observability (metrics) ----
variable "observability_namespace" {
  type = string
}

variable "observability_storage_class" {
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

variable "observability_stack" {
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

variable "apigw_sites" {
  type = map(object({
    host            = string
    gateway         = string
    cert_ssm        = string
    upstream_prefix = string
    waf_rate_limit  = number
    allowed_cidrs   = optional(list(string), [])
    rate            = number
    burst           = number
  }))
  description = "Public sites without Cognito, for example Grafana. gateway is a key of istio_gateways (its host is where the traffic goes), upstream_prefix the path on it, allowed_cidrs limits who can reach the site (empty = open)"
}

# ---- Stripe (test mode) ----
variable "stripe" {
  type = object({
    secret_name          = string
    secret_recovery_days = number
    placeholder          = string
  })
  description = "Secrets Manager secret with the Stripe keys read by the payment service. Terraform creates it with placeholders; put the real test keys in with put-secret-value"
}

variable "eks_log_retention_days" {
  type        = number
  description = "Days the EKS control plane logs stay in CloudWatch"
}

variable "imds_hop_limit" {
  type        = number
  description = "Hop limit of the instance metadata service on the managed and Karpenter nodes (1 = pods cannot read the node's IAM credentials)"
}

variable "eks_vpc_cni_network_policy" {
  type        = bool
  description = "Enforce Kubernetes NetworkPolicy objects (VPC CNI add-on setting)"
}
