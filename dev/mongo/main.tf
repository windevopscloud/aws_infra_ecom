data "aws_caller_identity" "current" {}

locals {
  registry     = "${data.aws_caller_identity.current.account_id}.dkr.ecr.${var.aws_region}.amazonaws.com"
  image_base   = "${local.registry}/${var.operator.image_path}"
  ns           = var.namespace
  name         = var.cluster.name
  headless_svc = "${local.name}-svc"
  member_hosts = [for i in range(var.cluster.members) : "${local.name}-${i}.${local.headless_svc}.${local.ns}.svc.cluster.local"]
  hosts_string = join(",", [for h in local.member_hosts : "${h}:${var.cluster.port}"])
}

resource "kubernetes_namespace_v1" "mongo" {
  metadata {
    name = local.ns
  }
}

# gp3 volumes for the members (the EBS CSI driver add-on is installed by the eks module)
resource "kubernetes_storage_class_v1" "mongo" {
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

# ---- TLS: private CA and one server certificate for all members ----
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
    ["*.${local.headless_svc}.${local.ns}.svc.cluster.local", "${local.headless_svc}.${local.ns}.svc.cluster.local"],
    local.member_hosts
  )

  subject {
    common_name = "${local.headless_svc}.${local.ns}.svc.cluster.local"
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
    namespace = kubernetes_namespace_v1.mongo.metadata[0].name
  }
  type = "kubernetes.io/tls"
  data = {
    "tls.crt" = tls_locally_signed_cert.server.cert_pem
    "tls.key" = tls_private_key.server.private_key_pem
  }
}

resource "kubernetes_config_map_v1" "ca" {
  metadata {
    name      = "${local.name}-ca"
    namespace = kubernetes_namespace_v1.mongo.metadata[0].name
  }
  data = {
    "ca.crt" = tls_self_signed_cert.ca.cert_pem
  }
}

# ---- Users: password in a Kubernetes secret (read by the operator) and in Secrets Manager (read by the services) ----
resource "random_password" "user" {
  for_each = var.users

  length  = var.cluster.password_length
  special = false
}

resource "kubernetes_secret_v1" "user" {
  for_each = var.users

  metadata {
    name      = "${local.name}-user-${each.key}"
    namespace = kubernetes_namespace_v1.mongo.metadata[0].name
  }
  data = {
    password = random_password.user[each.key].result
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
    username    = each.key
    password    = random_password.user[each.key].result
    auth_db     = each.value.auth_db
    hosts       = local.hosts_string
    replica_set = local.name
    tls         = true
    ca_pem      = tls_self_signed_cert.ca.cert_pem
    uri         = "mongodb://${each.key}:${random_password.user[each.key].result}@${local.hosts_string}/${each.value.auth_db}?replicaSet=${local.name}&tls=true&authSource=${each.value.auth_db}"
  })
}

# ---- Operator (images from ECR) ----
resource "helm_release" "operator" {
  name       = var.operator.release_name
  namespace  = kubernetes_namespace_v1.mongo.metadata[0].name
  repository = var.operator.chart_repository
  chart      = "community-operator"
  version    = var.operator.chart_version
  wait       = var.operator.helm_wait
  timeout    = var.operator.helm_timeout

  values = [yamlencode({
    operator = {
      operatorImageName = var.operator.operator.name
      version           = var.operator.operator.version
      replicas          = var.operator.replicas
      resources         = var.operator.resources
    }
    agent              = var.operator.agent
    versionUpgradeHook = var.operator.version_upgrade_hook
    readinessProbe     = var.operator.readiness_probe
    mongodb = {
      name      = var.operator.mongod.name
      repo      = local.image_base
      imageType = var.operator.mongod.image_type
    }
    registry = {
      agent              = local.image_base
      versionUpgradeHook = local.image_base
      readinessProbe     = local.image_base
      operator           = local.image_base
      pullPolicy         = var.operator.pull_policy
    }
  })]
}

# ---- Replica set as a custom resource, through a local chart (no CRD needed at plan time) ----
locals {
  replica_set = {
    apiVersion = "mongodbcommunity.mongodb.com/v1"
    kind       = "MongoDBCommunity"
    metadata = {
      name      = local.name
      namespace = local.ns
    }
    spec = {
      type    = "ReplicaSet"
      members = var.cluster.members
      version = var.cluster.mongodb_version
      security = {
        authentication = { modes = ["SCRAM"] }
        # TLS only: members and clients must use TLS
        tls = {
          enabled                 = true
          optional                = false
          certificateKeySecretRef = { name = kubernetes_secret_v1.server_tls.metadata[0].name }
          caConfigMapRef          = { name = kubernetes_config_map_v1.ca.metadata[0].name }
        }
      }
      users = [for u, v in var.users : {
        name = u
        db   = v.auth_db
        passwordSecretRef = {
          name = kubernetes_secret_v1.user[u].metadata[0].name
          key  = "password"
        }
        roles                      = v.roles
        scramCredentialsSecretName = "${local.name}-${u}-scram"
      }]
      statefulSet = {
        spec = {
          template = {
            spec = {
              nodeSelector = var.cluster.node_selector
              tolerations  = var.cluster.tolerations
              # one member per node
              affinity = {
                podAntiAffinity = {
                  requiredDuringSchedulingIgnoredDuringExecution = [{
                    topologyKey   = var.cluster.spread_topology_key
                    labelSelector = { matchLabels = { app = local.headless_svc } }
                  }]
                }
              }
              containers = [
                { name = "mongod", resources = var.cluster.mongod_resources },
                { name = "mongodb-agent", resources = var.cluster.agent_resources },
              ]
              # the operator adds two init containers that request 500m CPU each by default: shrink them
              initContainers = [
                { name = "mongod-posthook", resources = var.cluster.init_resources },
                { name = "mongodb-agent-readinessprobe", resources = var.cluster.init_resources },
              ]
            }
          }
          volumeClaimTemplates = [
            {
              metadata = { name = "data-volume" }
              spec = {
                accessModes      = ["ReadWriteOnce"]
                storageClassName = var.storage_class.name
                resources        = { requests = { storage = var.cluster.data_volume_size } }
              }
            },
            {
              metadata = { name = "logs-volume" }
              spec = {
                accessModes      = ["ReadWriteOnce"]
                storageClassName = var.storage_class.name
                resources        = { requests = { storage = var.cluster.logs_volume_size } }
              }
            },
          ]
        }
      }
    }
  }
}

resource "helm_release" "cluster" {
  name      = "${local.name}-manifests"
  namespace = kubernetes_namespace_v1.mongo.metadata[0].name
  chart     = "${path.module}/charts/manifests"
  wait      = true
  timeout   = var.operator.helm_timeout

  values = [yamlencode({
    objects = [local.replica_set]
  })]

  depends_on = [helm_release.operator, kubernetes_storage_class_v1.mongo]
}
