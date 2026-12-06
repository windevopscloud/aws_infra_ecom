state_bucket_name = "windevopscloud-terraform-bucket"
aws_region        = "us-east-1"
environment       = "dev"

# EKS (n-2 on purpose, to practise the 1.35 -> 1.36 -> 1.37 upgrade)
eks_cluster_name            = "ecom-eks-cluster"
eks_version                 = "1.35"
eks_addon_coredns           = "v1.14.7-eksbuild.35"
eks_addon_kube_proxy        = "v1.35.3-eksbuild.69"
eks_addon_vpc_cni           = "v1.23.3-eksbuild.2"
eks_addon_ebs_csi_driver    = "v1.69.0-eksbuild.1"
eks_addon_secrets_store_csi = "v3.2.0-eksbuild.1"
eks_addon_metrics_server    = "" # empty = AWS default for this EKS version; pin with: aws eks describe-addon-versions --addon-name metrics-server --kubernetes-version 1.35

secrets_store_csi_sync_secret            = true
secrets_store_csi_rotation_enabled       = true
secrets_store_csi_rotation_poll_interval = "15s"

# system node group (Karpenter adds the rest later)
lt_desired_size   = 2
lt_max_size       = 2
lt_min_size       = 2
lt_instance_types = ["m5.large"]
lt_disk_size      = 50
lt_key_name       = null

# Karpenter (nodes beyond the 3 system nodes)
karpenter_namespace             = "kube-system"
karpenter_service_account_name  = "karpenter"
karpenter_chart_repository      = "oci://public.ecr.aws/karpenter"
karpenter_version               = "1.14.0"
karpenter_image_repository_name = "karpenter"
karpenter_image_tag             = "1.14.0"
karpenter_replicas              = 1
karpenter_controller_resources = {
  requests = { cpu = "100m", memory = "256Mi" }
  limits   = { memory = "512Mi" }
}
karpenter_isolated_vpc                         = true # no VPC endpoint for the pricing API
karpenter_helm_timeout                         = 900
karpenter_interruption_queue_retention_seconds = 300
# al2023@latest = nodes move to every new Amazon Linux image. To pin, use al2023@v<date> (the date in the AMI name), found with:
#   aws ssm get-parameter --name /aws/service/eks/optimized-ami/1.35/amazon-linux-2023/x86_64/standard/recommended/image_name --query Parameter.Value --output text
# the name ends with -v20260xxx: use that as al2023@v20260xxx
karpenter_ami_alias        = "al2023@latest"
karpenter_node_volume_size = 20

# Sandbox limits: only t3/t3a up to medium, m4.large, m5.large; max 9 instances in the account (6 already used:
# 1 runner, tools box, 3 system nodes; the system nodes go to 2 later). Layout: 2 system + stateful 1 + platform 3 + general up to 1.
karpenter_nodepools = {
  # apps and other stateless pods; no taint, so pods without special settings land here
  general = {
    capacity_types       = ["spot", "on-demand"] # set ["on-demand"] if the sandbox refuses spot
    instance_types       = ["m5.large", "m4.large", "t3.medium", "t3a.medium"]
    cpu_limit            = 2 # at most 1 extra node for service overflow
    consolidation_policy = "WhenEmptyOrUnderutilized"
    consolidate_after    = "5m"
    expire_after         = "720h"
    labels               = { node-pool = "general" }
    taints               = []
  }

  # Cassandra and metrics (Prometheus, Grafana): 1 node, on-demand only, tainted
  stateful = {
    capacity_types       = ["on-demand"] # keep on-demand: stateful workloads
    instance_types       = ["m5.large", "m4.large"]
    cpu_limit            = 2
    consolidation_policy = "WhenEmpty" # never move stateful pods just to save money
    consolidate_after    = "5m"
    expire_after         = "720h"
    labels               = { node-pool = "stateful" }
    taints               = [{ key = "workload", value = "stateful", effect = "NoSchedule" }]
  }

  # Kafka, RabbitMQ, Mongo (one pod each per node) plus logs and traces: 3 nodes, on-demand only, tainted
  platform = {
    capacity_types       = ["on-demand"]
    instance_types       = ["m5.large", "m4.large"]
    cpu_limit            = 6
    consolidation_policy = "WhenEmpty"
    consolidate_after    = "5m"
    expire_after         = "720h"
    labels               = { node-pool = "platform" }
    taints               = [{ key = "workload", value = "platform", effect = "NoSchedule" }]
  }
}

# AWS Load Balancer Controller (image tag must match mirror/images.json)
lbc_namespace             = "kube-system"
lbc_service_account_name  = "aws-load-balancer-controller"
lbc_chart_repository      = "https://aws.github.io/eks-charts"
lbc_chart_version         = "1.14.0"
lbc_image_repository_name = "aws-load-balancer-controller"
lbc_image_tag             = "v2.14.1"
lbc_replicas              = 1
lbc_enable_shield         = false # no VPC endpoint for these APIs, and they are not used here
lbc_enable_waf            = false
lbc_enable_wafv2          = false
lbc_helm_timeout          = 600

# Istio (images pilot and proxyv2 with this tag must be in ECR: mirror/images.json)
istio_namespace           = "istio-system"
istio_chart_repository    = "https://blob.istio.io/istio-release/charts"
istio_version             = "1.31.4"
istio_replicas            = 1
istio_autoscale_enabled   = false # fixed istiod replicas; the default HPA was idle without metrics-server
istio_access_log_file     = "/dev/stdout"
istio_access_log_encoding = "JSON"
istio_helm_wait           = true
istio_helm_timeout        = 600
istio_resources = {
  requests = { cpu = "100m", memory = "512Mi" }
  limits   = { memory = "1Gi" }
}

# One internal NLB and Istio ingress gateway per entry; the certificate is the wildcard from Secrets Manager
istio_gateways = {
  ext = {
    namespace    = "istio-ingress-ext"
    release_name = "ingress-ext"
    host         = "extsvc-ecom.windevopscloud.com"
    nlb_name     = "dev-ecom-ext-nlb"
  }
  int = {
    namespace    = "istio-ingress-int"
    release_name = "ingress-int"
    host         = "intsvc-ecom.windevopscloud.com"
    nlb_name     = "dev-ecom-int-nlb"
  }
}
istio_gateway_replicas                 = 1
istio_gateway_service_port             = 443
istio_gateway_target_port              = 8443
istio_gateway_health_check_port        = 15021
istio_gateway_health_check_path        = "/healthz/ready"
istio_gateway_tls_secret_name          = "ecom/dev/wildcard-tls" # created by import-acm-cert (TLS_SECRET_NAME there must match)
istio_gateway_tls_json_certificate_key = "certificate"
istio_gateway_tls_json_private_key_key = "private_key"
istio_gateway_tls_secret_suffix        = "-tls"
istio_gateway_tls_mount_path           = "/etc/istio/tls"
istio_gateway_resources = {
  requests = { cpu = "100m", memory = "128Mi" }
  limits   = { cpu = "1", memory = "512Mi" }
}

# Outbound from the pods (through the NAT gateway). Stripe calls need 443; narrow the CIDRs if you want to allow-list
node_egress_rules = {
  https_internet = {
    protocol    = "tcp"
    port        = 443
    cidrs       = ["0.0.0.0/0"]
    description = "HTTPS to the internet via the NAT gateway (Stripe, Cognito token calls)"
  }
}

# Cognito. Certificates for the auth domains come from the import-acm-cert workflow (ARNs in SSM)
cognito_ssm_prefix           = "/ecom-dev"
cognito_secret_prefix        = "cognito/ecom-dev"
cognito_test_password_length = 16
cognito_pools = {
  # shoppers: register themselves
  customers = {
    pool_name          = "ecom-customers-dev"
    resource_server_id = "ext-api"
    scopes             = ["catalog.read", "cart.write", "order.write", "payment.write", "delivery.read"]
    self_signup        = true
    auth_domain        = "extauth-ecom.windevopscloud.com"
    auth_cert_ssm      = "/ecom-dev/acm/authext-cert-arn"
    web_client = {
      name          = "web-customers"
      scopes        = ["catalog.read", "cart.write", "order.write", "payment.write", "delivery.read"]
      callback_urls = ["https://ecom.windevopscloud.com/callback", "http://localhost:8765/callback"] # localhost: scripts/order_test.py in ecom_app
      logout_urls   = ["https://ecom.windevopscloud.com/"]
      token_minutes = 60
    }
    test_users = ["customer1@example.com"]
  }

  # backoffice staff: created by an admin
  staff = {
    pool_name          = "ecom-staff-dev"
    resource_server_id = "int-api"
    scopes             = ["backoffice.write", "inventory.write", "order.write", "delivery.write", "driver.write", "notification.write"]
    self_signup        = false
    auth_domain        = "intauth-ecom.windevopscloud.com"
    auth_cert_ssm      = "/ecom-dev/acm/authint-cert-arn"
    web_client = {
      name          = "web-staff"
      scopes        = ["backoffice.write", "inventory.write", "order.write", "delivery.write", "driver.write", "notification.write"]
      callback_urls = ["https://admin-ecom.windevopscloud.com/callback"]
      logout_urls   = ["https://admin-ecom.windevopscloud.com/"]
      token_minutes = 60
    }
    test_users = ["staff1"]
    mfa        = "OPTIONAL" # staff can add an authenticator app (TOTP) at the sign-in page
  }
}

# API Gateways (keys match istio_gateways: ext = customers, extsvc-ecom; int = staff, intsvc-ecom; both public, Cognito protected)
apigw_apis = {
  ext = {
    pool           = "customers"
    cert_ssm       = "/ecom-dev/acm/extapi-cert-arn"
    private        = false
    routes         = { catalog = "catalog.read", cart = "cart.write", order = "order.write", payment = "payment.write", delivery = "delivery.read" }
    open_routes    = ["stripe"]                        # POST /webhooks/stripe, no Cognito: the payment service checks the Stripe signature
    cors_origin    = "https://ecom.windevopscloud.com" # the storefront calls this API from the browser
    waf_rate_limit = 1000
    rate           = 50
    burst          = 100
  }
  int = {
    pool     = "staff"
    cert_ssm = "/ecom-dev/acm/intapi-cert-arn"
    # public so the admin UI (admin-ecom) can call it from a browser; every call still needs a staff Cognito token with the right scope
    private        = false
    waf_rate_limit = 500
    cors_origin    = "https://admin-ecom.windevopscloud.com"
    routes         = { backoffice = "backoffice.write", inventory = "inventory.write", order = "order.write", delivery = "delivery.write", driver = "driver.write", notification = "notification.write" }
    open_routes    = []
    rate           = 50
    burst          = 100
  }
}
apigw_api_base_path               = "api"
apigw_open_base_path              = "webhooks"
apigw_stage_name                  = "live"
apigw_security_policy             = "SecurityPolicy_TLS13_1_2_2021_06"
apigw_endpoint_access_mode        = "BASIC"
apigw_private_api_ip_address_type = "dualstack"
apigw_insecure_skip_verification  = false # the Istio ingress gateway now serves the real wildcard certificate
apigw_nlb_wait_attempts           = 90
apigw_nlb_wait_interval_seconds   = 10
apigw_waf_managed_rule_group      = "AWSManagedRulesCommonRuleSet"

# Public sites without Cognito (the site has its own login). CNAME at the DNS provider: host -> output site_domain_names
apigw_sites = {
  grafana = {
    host            = "grafana-ecom.windevopscloud.com"
    gateway         = "ext"
    cert_ssm        = "/ecom-dev/acm/extapi-cert-arn" # the same wildcard certificate
    upstream_prefix = "grafana"
    waf_rate_limit  = 500
    allowed_cidrs   = [] # empty = open to the internet; put your public IP as "x.x.x.x/32" to lock it down
    rate            = 20
    burst           = 40
  }
  # Storefront: served by the catalog service (/shop) through the ext Istio ingress gateway. The API it calls is extsvc-ecom (Cognito customers pool)
  shop = {
    host            = "ecom.windevopscloud.com"
    gateway         = "ext"
    cert_ssm        = "/ecom-dev/acm/extapi-cert-arn" # the same wildcard certificate
    upstream_prefix = "shop"
    waf_rate_limit  = 500
    allowed_cidrs   = [] # empty = open to the internet (shoppers sign in with Cognito)
    rate            = 20
    burst           = 40
  }
  # Admin UI: served by the backoffice service (/ui) through the int Istio ingress gateway. The API it calls is intsvc-ecom (Cognito staff pool)
  admin = {
    host            = "admin-ecom.windevopscloud.com"
    gateway         = "int"
    cert_ssm        = "/ecom-dev/acm/extapi-cert-arn" # the same wildcard certificate
    upstream_prefix = "ui"
    waf_rate_limit  = 500
    allowed_cidrs   = [] # empty = open to the internet (the login is the protection); "x.x.x.x/32" locks it to your IP
    rate            = 20
    burst           = 40
  }
}

# Istio Gateway objects and temporary fixed-response routes (remove an entry when the real service is deployed)
istio_gateway_selector_label = "istio"
istio_gateway_port_name      = "https"
istio_gateway_tls_mode       = "SIMPLE"
# Temporary fixed responses to test API Gateway to Istio before services exist; empty now that the services are routed
istio_smoke_routes = {
  ext = []
  int = []
}
# Routes to the services in namespace ecom (same prefixes as apigw_apis). ext = customers, int = staff
istio_service_routes = {
  ext = [
    { prefix = "/api/catalog", service = "catalog", namespace = "ecom", port = 8080 },
    { prefix = "/api/cart", service = "cart", namespace = "ecom", port = 8080 },
    { prefix = "/api/order", service = "order", namespace = "ecom", port = 8080 },
    { prefix = "/api/payment", service = "payment", namespace = "ecom", port = 8080 },
    { prefix = "/api/delivery", service = "delivery", namespace = "ecom", port = 8080 },
    { prefix = "/webhooks/stripe", service = "payment", namespace = "ecom", port = 8080 },
    # Storefront (site shop in apigw_sites): static page served by the catalog service
    { prefix = "/shop", service = "catalog", namespace = "ecom", port = 8080 },
    # Grafana (site grafana-ecom in apigw_sites): /grafana/x on the Istio ingress gateway becomes /x, with the public host name as Host header
    { prefix = "/grafana/", service = "grafana", namespace = "observability", port = 80, rewrite = "/", authority = "grafana-ecom.windevopscloud.com" },
  ]
  int = [
    { prefix = "/api/backoffice", service = "backoffice", namespace = "ecom", port = 8080 },
    { prefix = "/api/inventory", service = "inventory", namespace = "ecom", port = 8080 },
    { prefix = "/api/order", service = "order", namespace = "ecom", port = 8080 },
    { prefix = "/api/delivery", service = "delivery", namespace = "ecom", port = 8080 },
    { prefix = "/api/driver", service = "driver", namespace = "ecom", port = 8080 },
    { prefix = "/api/notification", service = "notification", namespace = "ecom", port = 8080 },
    # Admin UI (site admin-ecom in apigw_sites): static page served by the backoffice service
    { prefix = "/ui", service = "backoffice", namespace = "ecom", port = 8080 },
  ]
}

# Kafka: Strimzi operator + 3 brokers (KRaft, controller+broker on each) on the 3 system nodes, one per node.
# Images strimzi/operator:<version> and strimzi/kafka:<version>-kafka-<kafka version> must be mirrored (mirror/images.json)
kafka_namespace = "kafka"
kafka_operator = {
  release_name     = "strimzi"
  chart_repository = "https://strimzi.io/charts/"
  version          = "1.2.0"
  replicas         = 1
  resources = {
    requests = { cpu = "100m", memory = "256Mi" }
    limits   = { memory = "512Mi" }
  }
  helm_wait    = true
  helm_timeout = 600
}
kafka_storage_class = {
  create          = true
  name            = "gp3-encrypted"
  provisioner     = "ebs.csi.aws.com"
  volume_type     = "gp3"
  encrypted       = true
  fs_type         = "ext4"
  reclaim_policy  = "Delete"
  binding_mode    = "WaitForFirstConsumer"
  allow_expansion = true
}
kafka_cluster = {
  name                 = "ecom-kafka"
  node_pool_name       = "dual"
  kafka_version        = "4.2.0"
  replicas             = 3
  roles                = ["controller", "broker"]
  node_selector        = { "node-pool" = "platform" }
  tolerations          = [{ key = "workload", operator = "Equal", value = "platform", effect = "NoSchedule" }]
  spread_topology_key  = "kubernetes.io/hostname"
  storage_size         = "20Gi"
  storage_delete_claim = true # dev: volumes are removed with the cluster
  resources = {
    requests = { cpu = "250m", memory = "1Gi" }
    limits   = { memory = "1536Mi" }
  }
  jvm_options = { "-Xms" = "512m", "-Xmx" = "768m" }
  config = {
    "default.replication.factor"               = "3"
    "min.insync.replicas"                      = "2"
    "offsets.topic.replication.factor"         = "3"
    "transaction.state.log.replication.factor" = "3"
    "transaction.state.log.min.isr"            = "2"
    "auto.create.topics.enable"                = "false"
  }
  listener = { name = "tls", port = 9093 }
  ca       = { validity_days = 365, renewal_days = 30 }
  entity_operator_resources = {
    requests = { cpu = "50m", memory = "128Mi" }
    limits   = { memory = "256Mi" }
  }
}
kafka_topics = {
  "ecom.order.events"        = { partitions = 3, replicas = 3, config = { "retention.ms" = "604800000" } }
  "ecom.payment.events"      = { partitions = 3, replicas = 3, config = { "retention.ms" = "604800000" } }
  "ecom.inventory.events"    = { partitions = 3, replicas = 3, config = { "retention.ms" = "604800000" } }
  "ecom.delivery.events"     = { partitions = 3, replicas = 3, config = { "retention.ms" = "604800000" } }
  "ecom.notification.events" = { partitions = 3, replicas = 3, config = { "retention.ms" = "604800000" } }
  "ecom.catalog.events"      = { partitions = 3, replicas = 3, config = { "cleanup.policy" = "compact" } }
}
# One TLS client certificate per service; ACLs limit what each can write and read (consumer groups use the <service>- prefix)
kafka_users = {
  order = { acls = [
    { resource_type = "topic", name = "ecom.order.events", pattern_type = "literal", operations = ["Write", "Describe"] },
    { resource_type = "topic", name = "ecom.payment.events", pattern_type = "literal", operations = ["Read", "Describe"] },
    { resource_type = "topic", name = "ecom.inventory.events", pattern_type = "literal", operations = ["Read", "Describe"] },
    { resource_type = "topic", name = "ecom.delivery.events", pattern_type = "literal", operations = ["Read", "Describe"] },
    { resource_type = "group", name = "order-", pattern_type = "prefix", operations = ["Read"] }
  ] }
  payment = { acls = [
    { resource_type = "topic", name = "ecom.payment.events", pattern_type = "literal", operations = ["Write", "Describe"] },
    { resource_type = "topic", name = "ecom.order.events", pattern_type = "literal", operations = ["Read", "Describe"] },
    { resource_type = "group", name = "payment-", pattern_type = "prefix", operations = ["Read"] }
  ] }
  inventory = { acls = [
    { resource_type = "topic", name = "ecom.inventory.events", pattern_type = "literal", operations = ["Write", "Describe"] },
    { resource_type = "topic", name = "ecom.order.events", pattern_type = "literal", operations = ["Read", "Describe"] },
    { resource_type = "topic", name = "ecom.catalog.events", pattern_type = "literal", operations = ["Read", "Describe"] },
    { resource_type = "group", name = "inventory-", pattern_type = "prefix", operations = ["Read"] }
  ] }
  delivery = { acls = [
    { resource_type = "topic", name = "ecom.delivery.events", pattern_type = "literal", operations = ["Write", "Describe"] },
    { resource_type = "topic", name = "ecom.order.events", pattern_type = "literal", operations = ["Read", "Describe"] },
    { resource_type = "topic", name = "ecom.payment.events", pattern_type = "literal", operations = ["Read", "Describe"] },
    { resource_type = "group", name = "delivery-", pattern_type = "prefix", operations = ["Read"] }
  ] }
  notification = { acls = [
    { resource_type = "topic", name = "ecom.", pattern_type = "prefix", operations = ["Read", "Describe"] },
    { resource_type = "group", name = "notification-", pattern_type = "prefix", operations = ["Read"] }
  ] }
  catalog = { acls = [
    { resource_type = "topic", name = "ecom.catalog.events", pattern_type = "literal", operations = ["Write", "Describe"] }
  ] }
  cart = { acls = [
    { resource_type = "topic", name = "ecom.catalog.events", pattern_type = "literal", operations = ["Read", "Describe"] },
    { resource_type = "group", name = "cart-", pattern_type = "prefix", operations = ["Read"] }
  ] }
}

# ---- RDS ----
rds_config = {
  identifier             = "ecom-dev-pg"
  engine                 = "postgres"
  storage_encrypted      = true
  publicly_accessible    = false
  manage_master_password = true
  copy_tags_to_snapshot  = true
  engine_version         = "16"
  parameter_group_family = "postgres16"
  instance_class         = "db.t4g.small"
  allocated_storage      = 20
  max_allocated_storage  = 50
  storage_type           = "gp3"
  multi_az               = false
  db_name                = "ecom"
  master_username        = "ecomadmin"
  port                   = 5432
  ca_cert_identifier     = "rds-ca-rsa2048-g1"
  force_ssl              = true
  backup_retention_days  = 1
  deletion_protection    = false
  skip_final_snapshot    = true
  apply_immediately      = true
  auto_minor_upgrade     = true
  parameters             = {}
}

# ---- Redis ----
redis_config = {
  replication_group_id       = "ecom-dev-redis"
  description                = "ecom dev Redis"
  engine                     = "redis"
  engine_version             = "7.1"
  parameter_group_name       = "default.redis7"
  node_type                  = "cache.t4g.small"
  num_cache_clusters         = 1
  port                       = 6379
  transit_encryption_enabled = true
  at_rest_encryption_enabled = true
  auth_token_length          = 32
  secret_name                = "ecom/dev/redis"
  secret_recovery_days       = 0
  automatic_failover_enabled = false
  multi_az_enabled           = false
  snapshot_retention_days    = 0
  apply_immediately          = true
  auto_minor_upgrade         = true
}

# ---- MongoDB (Community Operator, 3-member replica set, TLS only) ----
# Images (mirror/images.json) are in ECR as <account>.dkr.ecr.<region>.amazonaws.com/<image_path>/<name>:<version>
mongo_namespace = "mongodb"
mongo_operator = {
  release_name     = "community-operator"
  chart_repository = "https://mongodb.github.io/helm-charts"
  chart_version    = "0.13.0"
  replicas         = 1
  resources = {
    requests = { cpu = "100m", memory = "200Mi" }
    limits   = { memory = "512Mi" }
  }
  helm_wait            = true
  helm_timeout         = 600
  image_path           = "mongodb"
  pull_policy          = "IfNotPresent"
  operator             = { name = "operator", version = "0.13.0" }
  agent                = { name = "agent", version = "108.0.6.8796-1" }
  version_upgrade_hook = { name = "upgrade-hook", version = "1.0.10" }
  readiness_probe      = { name = "readinessprobe", version = "1.0.23" }
  mongod               = { name = "server", image_type = "ubi8" }
}
mongo_storage_class = {
  create          = true
  name            = "gp3-mongo"
  provisioner     = "ebs.csi.aws.com"
  volume_type     = "gp3"
  encrypted       = true
  fs_type         = "ext4"
  reclaim_policy  = "Delete"
  binding_mode    = "WaitForFirstConsumer"
  allow_expansion = true
}
mongo_cluster = {
  name                = "ecom-mongo"
  mongodb_version     = "8.0.4-ubi8" # image tag in ECR is <version>-<image_type>, e.g. 8.0.4-ubi8
  members             = 3
  port                = 27017
  node_selector       = { "node-pool" = "platform" }
  tolerations         = [{ key = "workload", operator = "Equal", value = "platform", effect = "NoSchedule" }]
  spread_topology_key = "kubernetes.io/hostname"
  data_volume_size    = "10Gi"
  logs_volume_size    = "2Gi" # the operator adds a logs claim; it needs the storage class too
  mongod_resources = {
    requests = { cpu = "200m", memory = "512Mi" }
    limits   = { memory = "1Gi" }
  }
  agent_resources = {
    requests = { cpu = "50m", memory = "128Mi" }
    limits   = { memory = "512Mi" }
  }
  # operator init containers default to 500m CPU each: shrink so the pod fits
  init_resources = {
    requests = { cpu = "10m", memory = "32Mi" }
    limits   = { memory = "128Mi" }
  }
  tls = {
    rsa_bits         = 2048
    ca_valid_hours   = 87600
    cert_valid_hours = 8760
  }
  password_length      = 32
  secret_prefix        = "ecom/dev/mongo"
  secret_recovery_days = 0
}
# One SCRAM user per service that stores documents in Mongo (add a line per service); admin is for operations only
mongo_users = {
  admin = {
    auth_db = "admin"
    roles = [
      { name = "root", db = "admin" },
    ]
  }
  catalog = {
    auth_db = "admin"
    roles   = [{ name = "readWrite", db = "ecom_catalog" }]
  }
  notification = {
    auth_db = "admin"
    roles   = [{ name = "readWrite", db = "ecom_notification" }]
  }
  backoffice = {
    auth_db = "admin"
    roles   = [{ name = "readWrite", db = "ecom_backoffice" }]
  }
}

# ---- RabbitMQ (Cluster Operator, 3 nodes, TLS only) ----
# Images (mirror/images.json) are in ECR as <account>.dkr.ecr.<region>.amazonaws.com/<repository>:<tag>
rabbitmq_namespace = "rabbitmq"
rabbitmq_operator = {
  release_name     = "rabbitmq-operator"
  chart_repository = "oci://registry-1.docker.io/bitnamicharts"
  chart_name       = "rabbitmq-cluster-operator"
  chart_version    = "4.4.34"
  replicas         = 1
  resources = {
    requests = { cpu = "100m", memory = "128Mi" }
    limits   = { memory = "256Mi" }
  }
  helm_wait             = true
  helm_timeout          = 600
  pull_policy           = "IfNotPresent"
  allow_insecure_images = true # the chart rejects images not from Bitnami; ours are mirrored copies in ECR
  cluster_operator      = { repository = "rabbitmq-cluster-operator", tag = "2.16.1-debian-12-r0" }
  rabbitmq              = { repository = "rabbitmq", tag = "4.1.3-management" }
  credential_updater    = { repository = "rabbitmq-credential-updater", tag = "1.0.8-debian-12-r0" }
}
rabbitmq_storage_class = {
  create          = true
  name            = "gp3-rabbitmq"
  provisioner     = "ebs.csi.aws.com"
  volume_type     = "gp3"
  encrypted       = true
  fs_type         = "ext4"
  reclaim_policy  = "Delete"
  binding_mode    = "WaitForFirstConsumer"
  allow_expansion = true
}
rabbitmq_cluster = {
  name                = "ecom-rabbitmq"
  replicas            = 3
  node_selector       = { "node-pool" = "platform" }
  tolerations         = [{ key = "workload", operator = "Equal", value = "platform", effect = "NoSchedule" }]
  spread_topology_key = "kubernetes.io/hostname"
  storage_size        = "10Gi"
  resources = {
    requests = { cpu = "250m", memory = "1Gi" }
    limits   = { memory = "1Gi" }
  }
  additional_config = "ssl_options.verify = verify_none\nssl_options.fail_if_no_peer_cert = false" # extra rabbitmq.conf lines, one per line
  vhosts            = ["ecom"]
  tls = {
    rsa_bits         = 2048
    ca_valid_hours   = 87600
    cert_valid_hours = 8760
  }
  password_length      = 32
  secret_prefix        = "ecom/dev/rabbitmq"
  secret_recovery_days = 0
}
# One user per service that uses queues (add a line per service); admin is for the management UI and operations
rabbitmq_users = {
  admin = {
    tags        = ["administrator"]
    permissions = [{ vhost = "ecom", configure = ".*", write = ".*", read = ".*" }]
  }
  order = {
    tags        = []
    permissions = [{ vhost = "ecom", configure = ".*", write = ".*", read = ".*" }]
  }
  payment = {
    tags        = []
    permissions = [{ vhost = "ecom", configure = ".*", write = ".*", read = ".*" }]
  }
  delivery = {
    tags        = []
    permissions = [{ vhost = "ecom", configure = ".*", write = ".*", read = ".*" }]
  }
  notification = {
    tags        = []
    permissions = [{ vhost = "ecom", configure = ".*", write = ".*", read = ".*" }]
  }
}

# ---- Cassandra (cass-operator, 1 node for dev, client TLS only) ----
# Images (mirror/images.json) are in ECR as <account>.dkr.ecr.<region>.amazonaws.com/<repository>:<tag>
cassandra_namespace = "cassandra"
cassandra_operator = {
  release_name     = "cass-operator"
  chart_repository = "https://helm.k8ssandra.io/stable"
  chart_name       = "cass-operator"
  chart_version    = "0.68.2"
  replicas         = 1
  resources = {
    requests = { cpu = "100m", memory = "128Mi" }
    limits   = { memory = "512Mi" }
  }
  helm_wait                  = true
  helm_timeout               = 900
  pull_policy                = "IfNotPresent"
  admission_webhooks         = false # the webhooks need cert-manager, which is not installed
  disable_cert_manager_check = true
  operator_image             = { repository = "cass-operator", tag = "v1.33.2" }
  system_logger              = { tag = "v1.33.2" }
  config_builder             = { tag = "1.0-ubi" }
  k8ssandra_client           = { tag = "v0.9.5" }
}
cassandra_storage_class = {
  create          = true
  name            = "gp3-cassandra"
  provisioner     = "ebs.csi.aws.com"
  volume_type     = "gp3"
  encrypted       = true
  fs_type         = "ext4"
  reclaim_policy  = "Delete"
  binding_mode    = "WaitForFirstConsumer"
  allow_expansion = true
}
cassandra_cluster = {
  name           = "ecom-cassandra"
  datacenter     = "dc1"
  rack           = "rack1"
  server_version = "4.1.7" # image tag in ECR is 4.1.7-ubi; client TLS from PEM needs 4.1 or newer
  size           = 1
  port           = 9042
  # stateful nodes provided by Karpenter (the "stateful" pool is tainted workload=stateful); the system nodes have no CPU left
  node_selector = { "node-pool" = "stateful" }
  tolerations   = [{ key = "workload", operator = "Equal", value = "stateful", effect = "NoSchedule" }]
  resources = {
    requests = { cpu = "500m", memory = "2Gi" }
    limits   = { memory = "2Gi" }
  }
  data_volume_size  = "20Gi"
  initial_heap_size = "1G"
  max_heap_size     = "1G"
  superuser_name    = "ecomadmin"
  tls = {
    rsa_bits         = 2048
    ca_valid_hours   = 87600
    cert_valid_hours = 8760
  }
  password_length      = 32
  secret_prefix        = "ecom/dev/cassandra"
  secret_recovery_days = 0
}
# One login per service that uses Cassandra (add a line per service). no superuser; keyspaces and grants are created by the dbinit job (ecom_app)
cassandra_users = {
  order        = { superuser = false }
  delivery     = { superuser = false }
  driver       = { superuser = false }
  notification = { superuser = false }
}

# Service access to datastore secrets (names as created by the datastore modules)
service_access_namespace = "ecom"
service_access = {
  catalog      = { secrets = ["ecom/dev/mongo/catalog", "ecom/dev/redis"] }
  cart         = { secrets = ["ecom/dev/redis"] }
  order        = { secrets = ["ecom/dev/postgres/order", "ecom/dev/rabbitmq/order", "ecom/dev/cassandra/order", "ecom/dev/redis"] }
  payment      = { secrets = ["ecom/dev/postgres/payment", "ecom/dev/rabbitmq/payment", "ecom/dev/stripe"] }
  inventory    = { secrets = ["ecom/dev/postgres/inventory"] }
  delivery     = { secrets = ["ecom/dev/rabbitmq/delivery", "ecom/dev/cassandra/delivery"] }
  driver       = { secrets = ["ecom/dev/cassandra/driver"] }
  notification = { secrets = ["ecom/dev/mongo/notification", "ecom/dev/rabbitmq/notification", "ecom/dev/cassandra/notification"] }
  backoffice   = { secrets = ["ecom/dev/mongo/backoffice"] }
  # one-time job that creates databases, keyspaces and grants; the only role allowed to read admin logins
  dbinit = { secrets = ["ecom/dev/postgres/*", "rds!db-*", "ecom/dev/cassandra/ecomadmin"] }
}

# Per-service Postgres logins (secrets), created in the RDS instance by the dbinit job
postgres_access = {
  secret_prefix        = "ecom/dev/postgres"
  password_length      = 32
  secret_recovery_days = 0
  ssl_mode             = "verify-full"
  ssl_root_cert        = "/etc/ssl/rds-global-bundle.pem" # baked into the images (docker/Dockerfile)
}
postgres_users = {
  order     = { database = "ecom_order" }
  payment   = { database = "ecom_payment" }
  inventory = { database = "ecom_inventory" }
}

# ---- Observability: metrics only (Prometheus, kube-state-metrics, node-exporter, Grafana) on the stateful node ----
# Images (mirror/images.json) are in ECR as <account>.dkr.ecr.<region>.amazonaws.com/<repository>:<tag>
observability_namespace = "observability"
observability_storage_class = {
  create          = true
  name            = "gp3-observability"
  provisioner     = "ebs.csi.aws.com"
  volume_type     = "gp3"
  encrypted       = true
  fs_type         = "ext4"
  reclaim_policy  = "Delete"
  binding_mode    = "WaitForFirstConsumer"
  allow_expansion = true
}
observability_stack = {
  release_name    = "metrics"
  helm_wait       = true
  helm_timeout    = 600
  pull_policy     = "IfNotPresent"
  scrape_interval = "30s"
  node_selector   = { "node-pool" = "stateful" }
  tolerations     = [{ key = "workload", operator = "Equal", value = "stateful", effect = "NoSchedule" }]
  prometheus = {
    image        = { repository = "prometheus/prometheus", tag = "v3.5.0" }
    retention    = "7d"
    storage_size = "10Gi"
    resources = {
      requests = { cpu = "150m", memory = "768Mi" }
      limits   = { memory = "1Gi" }
    }
  }
  kube_state_metrics = {
    image = { repository = "kube-state-metrics/kube-state-metrics", tag = "v2.16.0" }
    resources = {
      requests = { cpu = "20m", memory = "64Mi" }
      limits   = { memory = "128Mi" }
    }
  }
  node_exporter = {
    image = { repository = "prometheus/node-exporter", tag = "v1.9.1" }
    port  = 9100
    resources = {
      requests = { cpu = "10m", memory = "32Mi" }
      limits   = { memory = "64Mi" }
    }
  }
  # logs and traces run on the platform nodes
  loki = {
    image         = { repository = "grafana/loki", tag = "3.5.0" }
    retention     = "168h"
    storage_size  = "10Gi"
    node_selector = { "node-pool" = "platform" }
    tolerations   = [{ key = "workload", operator = "Equal", value = "platform", effect = "NoSchedule" }]
    resources = {
      requests = { cpu = "100m", memory = "256Mi" }
      limits   = { memory = "512Mi" }
    }
  }
  tempo = {
    image         = { repository = "grafana/tempo", tag = "2.8.1" }
    retention     = "168h"
    storage_size  = "10Gi"
    node_selector = { "node-pool" = "platform" }
    tolerations   = [{ key = "workload", operator = "Equal", value = "platform", effect = "NoSchedule" }]
    resources = {
      requests = { cpu = "100m", memory = "256Mi" }
      limits   = { memory = "512Mi" }
    }
  }
  # log collector, one pod per node
  alloy = {
    image = { repository = "grafana/alloy", tag = "v1.10.0" }
    resources = {
      requests = { cpu = "20m", memory = "64Mi" }
      limits   = { memory = "256Mi" }
    }
  }
  grafana = {
    image = { repository = "grafana/grafana", tag = "12.1.0" }
    resources = {
      requests = { cpu = "50m", memory = "128Mi" }
      limits   = { memory = "256Mi" }
    }
    admin_user           = "admin"
    root_url             = "https://grafana-ecom.windevopscloud.com/"
    password_length      = 24
    secret_name          = "ecom/dev/grafana/admin"
    secret_recovery_days = 0
  }
}

# Stripe test keys: the secret is created with placeholders. Then run
#   aws secretsmanager put-secret-value --secret-id ecom/dev/stripe --secret-string '{"secret_key":"sk_test_...","publishable_key":"pk_test_...","webhook_secret":"whsec_..."}'
stripe = {
  secret_name          = "ecom/dev/stripe"
  secret_recovery_days = 0
  placeholder          = "not-set"
}

# ---- Node and cluster hardening ----
eks_log_retention_days     = 7
imds_hop_limit             = 1 # pods cannot read the node's IAM credentials (every AWS-calling pod here uses its own role)
eks_vpc_cni_network_policy = true
