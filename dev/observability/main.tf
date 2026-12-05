data "aws_caller_identity" "current" {}

locals {
  registry = "${data.aws_caller_identity.current.account_id}.dkr.ecr.${var.aws_region}.amazonaws.com"
  ns       = var.namespace

  prometheus_config = templatefile("${path.module}/files/prometheus.yml.tftpl", {
    scrape_interval    = var.stack.scrape_interval
    namespace          = local.ns
    node_exporter_port = var.stack.node_exporter.port
  })

  datasources = yamlencode({
    apiVersion = 1
    datasources = [{
      name      = "Prometheus"
      uid       = "prometheus"
      type      = "prometheus"
      access    = "proxy"
      url       = "http://prometheus.${local.ns}.svc:9090"
      isDefault = true
      editable  = false
      },
      {
        name     = "Loki"
        uid      = "loki"
        type     = "loki"
        access   = "proxy"
        url      = local.loki_url
        editable = false
      },
      {
        name     = "Tempo"
        uid      = "tempo"
        type     = "tempo"
        access   = "proxy"
        url      = "http://tempo.${local.ns}.svc:3200"
        editable = false
        jsonData = { tracesToLogsV2 = { datasourceUid = "loki", filterByTraceID = true } }
    }]
  })

  dashboard_providers = yamlencode({
    apiVersion = 1
    providers = [{
      name                  = "ecom"
      type                  = "file"
      disableDeletion       = true
      allowUiUpdates        = false
      updateIntervalSeconds = 60
      options               = { path = "/etc/grafana/dashboards" }
    }]
  })

  dashboard_overview = file("${path.module}/files/cluster-overview.json")
  dashboard_logs     = file("${path.module}/files/ecom-logs.json")

  loki_url = "http://loki.${local.ns}.svc:3100"

  loki_config = templatefile("${path.module}/files/loki.yaml.tftpl", {
    retention = var.stack.loki.retention
  })
  tempo_config = templatefile("${path.module}/files/tempo.yaml.tftpl", {
    retention = var.stack.tempo.retention
  })
  alloy_config = templatefile("${path.module}/files/alloy.config.tftpl", {
    loki_url = "${local.loki_url}/loki/api/v1/push"
  })
}

resource "kubernetes_namespace_v1" "observability" {
  metadata {
    name = local.ns
  }
}

# gp3 volume for the Prometheus data (the EBS CSI driver add-on is installed by the eks module)
resource "kubernetes_storage_class_v1" "observability" {
  count = var.storage_class.create ? 1 : 0

  metadata {
    name = var.storage_class.name
  }
  storage_provisioner    = var.storage_class.provisioner
  reclaim_policy         = var.storage_class.reclaim_policy
  volume_binding_mode    = var.storage_class.binding_mode
  allow_volume_expansion = var.storage_class.allow_expansion
  parameters = {
    type      = var.storage_class.volume_type
    encrypted = tostring(var.storage_class.encrypted)
    fsType    = var.storage_class.fs_type
  }
}

# ---- Grafana admin login: random password in Secrets Manager and in a Kubernetes Secret the pod reads ----
resource "random_password" "grafana_admin" {
  length  = var.stack.grafana.password_length
  special = false
}

resource "aws_secretsmanager_secret" "grafana_admin" {
  name                    = var.stack.grafana.secret_name
  recovery_window_in_days = var.stack.grafana.secret_recovery_days
}

resource "aws_secretsmanager_secret_version" "grafana_admin" {
  secret_id = aws_secretsmanager_secret.grafana_admin.id
  secret_string = jsonencode({
    username = var.stack.grafana.admin_user
    password = random_password.grafana_admin.result
  })
}

resource "kubernetes_secret_v1" "grafana_admin" {
  metadata {
    name      = "grafana-admin"
    namespace = kubernetes_namespace_v1.observability.metadata[0].name
  }
  data = {
    username = var.stack.grafana.admin_user
    password = random_password.grafana_admin.result
  }
}

# ---- Configuration files (kept out of the chart: Grafana legends use {{ }}, which Helm would try to expand) ----
resource "kubernetes_config_map_v1" "prometheus" {
  metadata {
    name      = "prometheus-config"
    namespace = kubernetes_namespace_v1.observability.metadata[0].name
  }
  data = {
    "prometheus.yml" = local.prometheus_config
  }
}

resource "kubernetes_config_map_v1" "grafana_datasources" {
  metadata {
    name      = "grafana-datasources"
    namespace = kubernetes_namespace_v1.observability.metadata[0].name
  }
  data = {
    "datasources.yaml" = local.datasources
  }
}

resource "kubernetes_config_map_v1" "grafana_dashboard_providers" {
  metadata {
    name      = "grafana-dashboard-providers"
    namespace = kubernetes_namespace_v1.observability.metadata[0].name
  }
  data = {
    "providers.yaml" = local.dashboard_providers
  }
}

resource "kubernetes_config_map_v1" "grafana_dashboards" {
  metadata {
    name      = "grafana-dashboards"
    namespace = kubernetes_namespace_v1.observability.metadata[0].name
  }
  data = {
    "cluster-overview.json" = local.dashboard_overview
    "ecom-logs.json"        = local.dashboard_logs
  }
}

resource "kubernetes_config_map_v1" "loki" {
  metadata {
    name      = "loki-config"
    namespace = kubernetes_namespace_v1.observability.metadata[0].name
  }
  data = {
    "loki.yaml" = local.loki_config
  }
}

resource "kubernetes_config_map_v1" "tempo" {
  metadata {
    name      = "tempo-config"
    namespace = kubernetes_namespace_v1.observability.metadata[0].name
  }
  data = {
    "tempo.yaml" = local.tempo_config
  }
}

resource "kubernetes_config_map_v1" "alloy" {
  metadata {
    name      = "alloy-config"
    namespace = kubernetes_namespace_v1.observability.metadata[0].name
  }
  data = {
    "config.alloy" = local.alloy_config
  }
}

# ---- The stack itself, through a local chart (images from ECR) ----
resource "helm_release" "stack" {
  name      = var.stack.release_name
  namespace = kubernetes_namespace_v1.observability.metadata[0].name
  chart     = "${path.module}/charts/stack"
  wait      = var.stack.helm_wait
  timeout   = var.stack.helm_timeout

  values = [yamlencode({
    namespace  = local.ns
    registry   = local.registry
    pullPolicy = var.stack.pull_policy

    prometheus = {
      image          = var.stack.prometheus.image
      retention      = var.stack.prometheus.retention
      storageSize    = var.stack.prometheus.storage_size
      storageClass   = var.storage_class.name
      resources      = var.stack.prometheus.resources
      nodeSelector   = var.stack.node_selector
      tolerations    = var.stack.tolerations
      configMapName  = kubernetes_config_map_v1.prometheus.metadata[0].name
      configChecksum = sha1(local.prometheus_config)
    }
    ksm = {
      image        = var.stack.kube_state_metrics.image
      resources    = var.stack.kube_state_metrics.resources
      nodeSelector = var.stack.node_selector
      tolerations  = var.stack.tolerations
    }
    loki = {
      image          = var.stack.loki.image
      storageSize    = var.stack.loki.storage_size
      storageClass   = var.storage_class.name
      resources      = var.stack.loki.resources
      nodeSelector   = var.stack.loki.node_selector
      tolerations    = var.stack.loki.tolerations
      configMapName  = kubernetes_config_map_v1.loki.metadata[0].name
      configChecksum = sha1(local.loki_config)
    }
    tempo = {
      image          = var.stack.tempo.image
      storageSize    = var.stack.tempo.storage_size
      storageClass   = var.storage_class.name
      resources      = var.stack.tempo.resources
      nodeSelector   = var.stack.tempo.node_selector
      tolerations    = var.stack.tempo.tolerations
      configMapName  = kubernetes_config_map_v1.tempo.metadata[0].name
      configChecksum = sha1(local.tempo_config)
    }
    alloy = {
      image          = var.stack.alloy.image
      resources      = var.stack.alloy.resources
      configMapName  = kubernetes_config_map_v1.alloy.metadata[0].name
      configChecksum = sha1(local.alloy_config)
    }
    nodeExporter = {
      image     = var.stack.node_exporter.image
      port      = var.stack.node_exporter.port
      resources = var.stack.node_exporter.resources
    }
    grafana = {
      image                = var.stack.grafana.image
      resources            = var.stack.grafana.resources
      nodeSelector         = var.stack.node_selector
      tolerations          = var.stack.tolerations
      rootUrl              = var.stack.grafana.root_url
      adminSecret          = kubernetes_secret_v1.grafana_admin.metadata[0].name
      datasourcesConfigMap = kubernetes_config_map_v1.grafana_datasources.metadata[0].name
      providersConfigMap   = kubernetes_config_map_v1.grafana_dashboard_providers.metadata[0].name
      dashboardsConfigMap  = kubernetes_config_map_v1.grafana_dashboards.metadata[0].name
      configChecksum       = sha1("${local.datasources}${local.dashboard_providers}${local.dashboard_overview}${local.dashboard_logs}")
    }
  })]

  depends_on = [kubernetes_storage_class_v1.observability]
}
