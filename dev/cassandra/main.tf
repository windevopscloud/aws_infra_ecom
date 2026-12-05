data "aws_caller_identity" "current" {}

locals {
  keystore_dir = "/etc/cass-tls"
  registry     = "${data.aws_caller_identity.current.account_id}.dkr.ecr.${var.aws_region}.amazonaws.com"
  ns           = var.namespace
  name         = var.cluster.name
  dc           = var.cluster.datacenter
  client_host  = "${local.name}-${local.dc}-service.${local.ns}.svc"
  all_pods     = "${local.name}-${local.dc}-all-pods-service"
}

resource "kubernetes_namespace_v1" "cassandra" {
  metadata {
    name = local.ns
  }
}

# gp3 volumes for the nodes (the EBS CSI driver add-on is installed by the eks module)
resource "kubernetes_storage_class_v1" "cassandra" {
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

# ---- TLS for client connections: private CA and one server certificate; an init step in the pod turns them into a PKCS12 keystore ----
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
  dns_names = [
    local.client_host,
    "${local.name}-${local.dc}-service.${local.ns}.svc.cluster.local",
    "*.${local.all_pods}.${local.ns}.svc.cluster.local",
    "${local.all_pods}.${local.ns}.svc.cluster.local",
    "localhost",
  ]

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

# Certificate and key for the init container that builds the keystore (the PEM SSL context factory is not used: its key reader
# treats the unencrypted key as password protected because the config builder adds a default keystore password)
resource "kubernetes_secret_v1" "server_tls" {
  metadata {
    name      = "${local.name}-server-tls"
    namespace = kubernetes_namespace_v1.cassandra.metadata[0].name
  }
  type = "kubernetes.io/tls"
  data = {
    "tls.crt" = tls_locally_signed_cert.server.cert_pem
    "tls.key" = tls_private_key.server.private_key_pem
  }
}

resource "random_password" "keystore" {
  length  = var.cluster.password_length
  special = false
}

# ---- Logins: passwords in Kubernetes secrets (read by the operator) and in Secrets Manager (read by the services) ----
resource "random_password" "superuser" {
  length  = var.cluster.password_length
  special = false
}

resource "kubernetes_secret_v1" "superuser" {
  metadata {
    name      = "${local.name}-superuser"
    namespace = kubernetes_namespace_v1.cassandra.metadata[0].name
  }
  data = {
    username = var.cluster.superuser_name
    password = random_password.superuser.result
  }

  # cass-operator adds its own watched label and annotation to these secrets
  lifecycle {
    ignore_changes = [metadata[0].annotations, metadata[0].labels]
  }
}

resource "random_password" "user" {
  for_each = var.users

  length  = var.cluster.password_length
  special = false
}

resource "kubernetes_secret_v1" "user" {
  for_each = var.users

  metadata {
    name      = "${local.name}-user-${each.key}"
    namespace = kubernetes_namespace_v1.cassandra.metadata[0].name
  }
  data = {
    username = each.key
    password = random_password.user[each.key].result
  }

  # cass-operator adds its own watched label and annotation to these secrets
  lifecycle {
    ignore_changes = [metadata[0].annotations, metadata[0].labels]
  }
}

resource "aws_secretsmanager_secret" "superuser" {
  name                    = "${var.cluster.secret_prefix}/${var.cluster.superuser_name}"
  recovery_window_in_days = var.cluster.secret_recovery_days
}

resource "aws_secretsmanager_secret_version" "superuser" {
  secret_id = aws_secretsmanager_secret.superuser.id
  secret_string = jsonencode({
    username   = var.cluster.superuser_name
    password   = random_password.superuser.result
    host       = local.client_host
    port       = var.cluster.port
    datacenter = local.dc
    tls        = true
    ca_pem     = tls_self_signed_cert.ca.cert_pem
  })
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
    username   = each.key
    password   = random_password.user[each.key].result
    host       = local.client_host
    port       = var.cluster.port
    datacenter = local.dc
    tls        = true
    ca_pem     = tls_self_signed_cert.ca.cert_pem
  })
}

# ---- Operator (images from ECR) ----
resource "helm_release" "operator" {
  name       = var.operator.release_name
  namespace  = kubernetes_namespace_v1.cassandra.metadata[0].name
  repository = var.operator.chart_repository
  chart      = var.operator.chart_name
  version    = var.operator.chart_version
  wait       = var.operator.helm_wait
  timeout    = var.operator.helm_timeout

  values = [yamlencode({
    image = {
      registry   = local.registry
      repository = var.operator.operator_image.repository
      tag        = var.operator.operator_image.tag
      pullPolicy = var.operator.pull_policy
    }
    replicaCount            = var.operator.replicas
    resources               = var.operator.resources
    admissionWebhooks       = { enabled = var.operator.admission_webhooks }
    disableCertManagerCheck = var.operator.disable_cert_manager_check
    global = {
      imageConfig = {
        # every image the operator starts (logger, config builder, client, Cassandra) is pulled from ECR
        overrides = { registry = local.registry, pullPolicy = var.operator.pull_policy }
        images = {
          "system-logger"    = { tag = var.operator.system_logger.tag }
          "config-builder"   = { tag = var.operator.config_builder.tag }
          "k8ssandra-client" = { tag = var.operator.k8ssandra_client.tag }
        }
      }
    }
  })]
}

# ---- CassandraDatacenter as a custom resource, through a local chart (no CRD needed at plan time) ----
locals {
  datacenter = {
    apiVersion = "cassandra.datastax.com/v1beta1"
    kind       = "CassandraDatacenter"
    metadata = {
      name      = local.dc
      namespace = local.ns
    }
    spec = {
      clusterName         = local.name
      serverType          = "cassandra"
      serverVersion       = var.cluster.server_version
      size                = var.cluster.size
      superuserSecretName = kubernetes_secret_v1.superuser.metadata[0].name
      users               = [for u, v in var.users : { secretName = kubernetes_secret_v1.user[u].metadata[0].name, superuser = v.superuser }]
      resources           = var.cluster.resources
      nodeSelector        = var.cluster.node_selector
      tolerations         = var.cluster.tolerations
      podTemplateSpec = {
        spec = {
          initContainers = [{
            name         = "build-keystore"
            image        = "${local.registry}/k8ssandra/cass-management-api:${var.cluster.server_version}-ubi"
            command      = ["sh", "-c", "openssl pkcs12 -export -in /tls/tls.crt -inkey /tls/tls.key -name cassandra -out /out/keystore.p12 -passout env:KEYSTORE_PASSWORD && chmod 644 /out/keystore.p12"]
            env          = [{ name = "KEYSTORE_PASSWORD", value = random_password.keystore.result }]
            volumeMounts = [{ name = "server-tls", mountPath = "/tls", readOnly = true }, { name = "keystore", mountPath = "/out" }]
          }]
          containers = [{
            name         = "cassandra"
            volumeMounts = [{ name = "keystore", mountPath = local.keystore_dir, readOnly = true }]
          }]
          volumes = [
            { name = "server-tls", secret = { secretName = kubernetes_secret_v1.server_tls.metadata[0].name } },
            { name = "keystore", emptyDir = {} }
          ]
        }
      }
      racks = [{ name = var.cluster.rack }]
      storageConfig = {
        cassandraDataVolumeClaimSpec = {
          storageClassName = var.storage_class.name
          accessModes      = ["ReadWriteOnce"]
          resources        = { requests = { storage = var.cluster.data_volume_size } }
        }
      }
      config = {
        "cassandra-yaml" = {
          authenticator = "PasswordAuthenticator"
          authorizer    = "CassandraAuthorizer"
          role_manager  = "CassandraRoleManager"
          # TLS only for clients: no plain-text connections; the keystore is built by the init container (podTemplateSpec)
          client_encryption_options = {
            enabled           = true
            optional          = false
            keystore          = "${local.keystore_dir}/keystore.p12"
            keystore_password = random_password.keystore.result
            store_type        = "PKCS12"
          }
        }
        "jvm-server-options" = {
          initial_heap_size = var.cluster.initial_heap_size
          max_heap_size     = var.cluster.max_heap_size
        }
      }
    }
  }
}

resource "helm_release" "cluster" {
  name      = "${local.name}-manifests"
  namespace = kubernetes_namespace_v1.cassandra.metadata[0].name
  chart     = "${path.module}/charts/manifests"
  wait      = true
  timeout   = var.operator.helm_timeout

  values = [yamlencode({
    objects = [local.datacenter]
  })]

  depends_on = [helm_release.operator, kubernetes_storage_class_v1.cassandra]
}
