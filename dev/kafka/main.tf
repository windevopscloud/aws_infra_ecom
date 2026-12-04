data "aws_caller_identity" "current" {}

locals {
  # Strimzi images are mirrored into ECR as strimzi/operator and strimzi/kafka (mirror/images.json)
  registry = "${data.aws_caller_identity.current.account_id}.dkr.ecr.${var.aws_region}.amazonaws.com"
  cluster  = var.cluster.name
  ns       = var.namespace
  labels   = { "strimzi.io/cluster" = local.cluster }
}

resource "kubernetes_namespace_v1" "kafka" {
  metadata {
    name = local.ns
  }
}

# gp3 volumes for the brokers (the EBS CSI driver add-on is installed by the eks module)
resource "kubernetes_storage_class_v1" "kafka" {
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

resource "helm_release" "operator" {
  name       = var.operator.release_name
  namespace  = kubernetes_namespace_v1.kafka.metadata[0].name
  repository = var.operator.chart_repository
  chart      = "strimzi-kafka-operator"
  version    = var.operator.version
  wait       = var.operator.helm_wait
  timeout    = var.operator.helm_timeout

  values = [yamlencode({
    defaultImageRegistry = local.registry
    defaultImageTag      = var.operator.version
    replicas             = var.operator.replicas
    resources            = var.operator.resources
  })]
}

locals {
  node_pool = {
    apiVersion = "kafka.strimzi.io/v1"
    kind       = "KafkaNodePool"
    metadata = {
      name      = var.cluster.node_pool_name
      namespace = local.ns
      labels    = local.labels
    }
    spec = {
      replicas = var.cluster.replicas
      roles    = var.cluster.roles
      storage = {
        type = "jbod"
        volumes = [{
          id          = 0
          type        = "persistent-claim"
          size        = var.cluster.storage_size
          class       = var.storage_class.name
          deleteClaim = var.cluster.storage_delete_claim
        }]
      }
      resources  = var.cluster.resources
      jvmOptions = var.cluster.jvm_options
      template = {
        pod = {
          # Strimzi has no nodeSelector in the pod template: pin the pool with node affinity (from var.cluster.node_selector)
          affinity = {
            nodeAffinity = {
              requiredDuringSchedulingIgnoredDuringExecution = {
                nodeSelectorTerms = [{
                  matchExpressions = [for k, v in var.cluster.node_selector : { key = k, operator = "In", values = [v] }]
                }]
              }
            }
            # one broker per node
            podAntiAffinity = {
              requiredDuringSchedulingIgnoredDuringExecution = [{
                topologyKey   = var.cluster.spread_topology_key
                labelSelector = { matchLabels = { "strimzi.io/pool-name" = var.cluster.node_pool_name } }
              }]
            }
          }
          tolerations = var.cluster.tolerations
        }
      }
    }
  }

  kafka = {
    apiVersion = "kafka.strimzi.io/v1"
    kind       = "Kafka"
    metadata = {
      name      = local.cluster
      namespace = local.ns
    }
    spec = {
      kafka = {
        version = var.cluster.kafka_version
        # TLS only: no plain-text listener. Clients authenticate with a certificate (KafkaUser type tls).
        listeners = [{
          name           = var.cluster.listener.name
          port           = var.cluster.listener.port
          type           = "internal"
          tls            = true
          authentication = { type = "tls" }
        }]
        authorization = { type = "simple" }
        config        = var.cluster.config
      }
      clusterCa = { validityDays = var.cluster.ca.validity_days, renewalDays = var.cluster.ca.renewal_days }
      clientsCa = { validityDays = var.cluster.ca.validity_days, renewalDays = var.cluster.ca.renewal_days }
      entityOperator = {
        topicOperator = { resources = var.cluster.entity_operator_resources }
        userOperator  = { resources = var.cluster.entity_operator_resources }
      }
    }
  }

  topics = [for name, t in var.topics : {
    apiVersion = "kafka.strimzi.io/v1"
    kind       = "KafkaTopic"
    metadata   = { name = name, namespace = local.ns, labels = local.labels }
    spec       = { partitions = t.partitions, replicas = t.replicas, config = t.config }
  }]

  users = [for name, u in var.users : {
    apiVersion = "kafka.strimzi.io/v1"
    kind       = "KafkaUser"
    metadata   = { name = name, namespace = local.ns, labels = local.labels }
    spec = {
      authentication = { type = "tls" }
      authorization = {
        type = "simple"
        acls = [for a in u.acls : {
          resource   = { type = a.resource_type, name = a.name, patternType = a.pattern_type }
          operations = a.operations
          host       = "*"
        }]
      }
    }
  }]
}

# Kafka cluster, topics and users as custom resources, through a local chart
resource "helm_release" "cluster" {
  name      = "${local.cluster}-manifests"
  namespace = kubernetes_namespace_v1.kafka.metadata[0].name
  chart     = "${path.module}/charts/manifests"
  wait      = true
  timeout   = var.operator.helm_timeout

  values = [yamlencode({
    objects = concat([local.node_pool, local.kafka], local.topics, local.users)
  })]

  depends_on = [helm_release.operator, kubernetes_storage_class_v1.kafka]
}
