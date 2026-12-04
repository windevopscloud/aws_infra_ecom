data "aws_caller_identity" "current" {}

locals {
  registry     = "${data.aws_caller_identity.current.account_id}.dkr.ecr.${var.aws_region}.amazonaws.com"
  ns           = var.namespace
  name         = var.cluster.name
  nodes_svc    = "${local.name}-nodes"
  client_host  = "${local.name}.${local.ns}.svc"
  amqps_port   = 5671
  mgmt_port    = 15671
  definitions  = "${local.name}-definitions"
  member_hosts = [for i in range(var.cluster.replicas) : "${local.name}-server-${i}.${local.nodes_svc}.${local.ns}"]
}

resource "kubernetes_namespace_v1" "rabbitmq" {
  metadata {
    name = local.ns
  }
}

# gp3 volumes for the nodes (the EBS CSI driver add-on is installed by the eks module)
resource "kubernetes_storage_class_v1" "rabbitmq" {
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

# ---- TLS: private CA and one server certificate for all nodes ----
resource "tls_private_key" "ca" {
  algorithm = "RSA"
  rsa_bits  = var.cluster.tls.rsa_bits
}

resource "tls_self_signed_cert" "ca" {
  private_key_pem       = tls_private_key.ca.private_key_pem
  is_ca_certificate     = true
  validity_period_hours = var.cluster.tls.ca_valid_hours
  allowed_uses          = ["cert_signing", "crl_signing", "digital_signature"]

  subject {
    common_name = "${local.name}-ca"
  }
}

resource "tls_private_key" "server" {
  algorithm = "RSA"
  rsa_bits  = var.cluster.tls.rsa_bits
}

resource "tls_cert_request" "server" {
  private_key_pem = tls_private_key.server.private_key_pem
  dns_names = concat(
    [
      local.client_host,
      "${local.name}.${local.ns}.svc.cluster.local",
      "*.${local.nodes_svc}.${local.ns}",
      "*.${local.nodes_svc}.${local.ns}.svc",
      "*.${local.nodes_svc}.${local.ns}.svc.cluster.local",
    ],
    local.member_hosts
  )

  subject {
    common_name = local.client_host
  }
}

resource "tls_locally_signed_cert" "server" {
  cert_request_pem      = tls_cert_request.server.cert_request_pem
  ca_private_key_pem    = tls_private_key.ca.private_key_pem
  ca_cert_pem           = tls_self_signed_cert.ca.cert_pem
  validity_period_hours = var.cluster.tls.cert_valid_hours
  allowed_uses          = ["digital_signature", "key_encipherment", "server_auth", "client_auth"]
}

resource "kubernetes_secret_v1" "server_tls" {
  metadata {
    name      = "${local.name}-server-tls"
    namespace = kubernetes_namespace_v1.rabbitmq.metadata[0].name
  }
  type = "kubernetes.io/tls"
  data = {
    "tls.crt" = tls_locally_signed_cert.server.cert_pem
    "tls.key" = tls_private_key.server.private_key_pem
  }
}

resource "kubernetes_secret_v1" "ca" {
  metadata {
    name      = "${local.name}-ca"
    namespace = kubernetes_namespace_v1.rabbitmq.metadata[0].name
  }
  data = {
    "ca.crt" = tls_self_signed_cert.ca.cert_pem
  }
}

# ---- Users: passwords in Secrets Manager (read by the services) and in a definitions file that RabbitMQ loads at boot ----
resource "random_password" "user" {
  for_each = var.users

  length  = var.cluster.password_length
  special = false
}

locals {
  definitions_json = jsonencode({
    vhosts = [for v in var.cluster.vhosts : { name = v }]
    users = [for u, v in var.users : {
      name     = u
      password = random_password.user[u].result
      tags     = join(",", v.tags)
    }]
    permissions = flatten([for u, v in var.users : [for p in v.permissions : {
      user      = u
      vhost     = p.vhost
      configure = p.configure
      write     = p.write
      read      = p.read
    }]])
  })
}

resource "kubernetes_secret_v1" "definitions" {
  metadata {
    name      = local.definitions
    namespace = kubernetes_namespace_v1.rabbitmq.metadata[0].name
  }
  data = {
    "definitions.json" = local.definitions_json
  }
}

resource "aws_secretsmanager_secret" "user" {
  for_each = var.users

  name                    = "${var.cluster.secret_prefix}/${each.key}"
  recovery_window_in_days = var.cluster.secret_recovery_days
}

resource "aws_secretsmanager_secret_version" "user" {
  for_each = var.users

  secret_id = aws_secretsmanager_secret.user[each.key].id
  secret_string = jsonencode({
    username  = each.key
    password  = random_password.user[each.key].result
    host      = local.client_host
    amqp_port = local.amqps_port
    mgmt_port = local.mgmt_port
    vhosts    = [for p in each.value.permissions : p.vhost]
    tls       = true
    ca_pem    = tls_self_signed_cert.ca.cert_pem
    uri       = length(each.value.permissions) > 0 ? "amqps://${each.key}:${random_password.user[each.key].result}@${local.client_host}:${local.amqps_port}/${each.value.permissions[0].vhost}" : "amqps://${each.key}:${random_password.user[each.key].result}@${local.client_host}:${local.amqps_port}/"
  })
}

# ---- Cluster operator (images from ECR) ----
resource "helm_release" "operator" {
  name       = var.operator.release_name
  namespace  = kubernetes_namespace_v1.rabbitmq.metadata[0].name
  repository = var.operator.chart_repository
  chart      = var.operator.chart_name
  version    = var.operator.chart_version
  wait       = var.operator.helm_wait
  timeout    = var.operator.helm_timeout

  values = [yamlencode({
    # the chart refuses images that are not Bitnami's own (ours come from ECR) unless this is true
    global = { security = { allowInsecureImages = var.operator.allow_insecure_images } }
    clusterOperator = {
      image = {
        registry   = local.registry
        repository = var.operator.cluster_operator.repository
        tag        = var.operator.cluster_operator.tag
        pullPolicy = var.operator.pull_policy
      }
      replicaCount = var.operator.replicas
      resources    = var.operator.resources
    }
    rabbitmqImage = {
      registry   = local.registry
      repository = var.operator.rabbitmq.repository
      tag        = var.operator.rabbitmq.tag
    }
    credentialUpdaterImage = {
      registry   = local.registry
      repository = var.operator.credential_updater.repository
      tag        = var.operator.credential_updater.tag
    }
    # The topology operator needs cert-manager for its webhooks; users and vhosts come from the definitions file instead
    msgTopologyOperator = { enabled = false }
  })]
}

# ---- RabbitmqCluster as a custom resource, through a local chart (no CRD needed at plan time) ----
locals {
  rabbitmq_cluster = {
    apiVersion = "rabbitmq.com/v1beta1"
    kind       = "RabbitmqCluster"
    metadata = {
      name      = local.name
      namespace = local.ns
    }
    spec = {
      replicas  = var.cluster.replicas
      image     = "${local.registry}/${var.operator.rabbitmq.repository}:${var.operator.rabbitmq.tag}"
      resources = var.cluster.resources
      persistence = {
        storageClassName = var.storage_class.name
        storage          = var.cluster.storage_size
      }
      # TLS only: AMQPS 5671 and management 15671, no plain listeners
      tls = {
        secretName             = kubernetes_secret_v1.server_tls.metadata[0].name
        caSecretName           = kubernetes_secret_v1.ca.metadata[0].name
        disableNonTLSListeners = true
      }
      rabbitmq = {
        additionalConfig = "load_definitions = /etc/rabbitmq-definitions/definitions.json\n${var.cluster.additional_config}"
      }
      # one node per Kubernetes node
      affinity = {
        podAntiAffinity = {
          requiredDuringSchedulingIgnoredDuringExecution = [{
            topologyKey   = var.cluster.spread_topology_key
            labelSelector = { matchLabels = { "app.kubernetes.io/name" = local.name } }
          }]
        }
      }
      override = {
        statefulSet = {
          spec = {
            template = {
              spec = {
                nodeSelector = var.cluster.node_selector
                tolerations  = var.cluster.tolerations
                volumes = [{
                  name   = "definitions"
                  secret = { secretName = kubernetes_secret_v1.definitions.metadata[0].name }
                }]
                containers = [{
                  name         = "rabbitmq"
                  volumeMounts = [{ name = "definitions", mountPath = "/etc/rabbitmq-definitions", readOnly = true }]
                }]
              }
            }
          }
        }
      }
    }
  }
}

resource "helm_release" "cluster" {
  name      = "${local.name}-manifests"
  namespace = kubernetes_namespace_v1.rabbitmq.metadata[0].name
  chart     = "${path.module}/charts/manifests"
  wait      = true
  timeout   = var.operator.helm_timeout

  values = [yamlencode({
    objects = [local.rabbitmq_cluster]
  })]

  depends_on = [helm_release.operator, kubernetes_storage_class_v1.rabbitmq]
}
