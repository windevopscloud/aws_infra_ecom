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

secrets_store_csi_sync_secret            = true
secrets_store_csi_rotation_enabled       = true
secrets_store_csi_rotation_poll_interval = "15s"

# system node group (Karpenter adds the rest later)
lt_desired_size   = 3
lt_max_size       = 3
lt_min_size       = 3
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
karpenter_ami_alias                            = "al2023@latest"
karpenter_node_volume_size                     = 20

# Sandbox limits: only t3/t3a up to medium, m4.large, m5.large; max 9 instances in the account (6 already used:
# 2 runners, tools box, 3 system nodes). cpu limits below allow at most 3 extra m5.large-size nodes.
karpenter_nodepools = {
  # apps and other stateless pods; no taint, so pods without special settings land here
  general = {
    capacity_types       = ["spot", "on-demand"] # set ["on-demand"] if the sandbox refuses spot
    instance_types       = ["m5.large", "m4.large", "t3.medium", "t3a.medium"]
    cpu_limit            = 4
    consolidation_policy = "WhenEmptyOrUnderutilized"
    consolidate_after    = "5m"
    expire_after         = "720h"
    labels               = { node-pool = "general" }
    taints               = []
  }

  # Cassandra, Kafka, RabbitMQ, Redis, Prometheus, Grafana, Loki: on-demand only, tainted
  stable = {
    capacity_types       = ["on-demand"] # keep on-demand: stateful workloads
    instance_types       = ["m5.large", "m4.large"]
    cpu_limit            = 2
    consolidation_policy = "WhenEmpty" # never move stateful pods just to save money
    consolidate_after    = "5m"
    expire_after         = "720h"
    labels               = { node-pool = "stable" }
    taints               = [{ key = "workload", value = "stateful", effect = "NoSchedule" }]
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
    host         = "extapi-ecom.windevopscloud.com"
    nlb_name     = "dev-ecom-ext-nlb"
  }
  int = {
    namespace    = "istio-ingress-int"
    release_name = "ingress-int"
    host         = "intapi-ecom.windevopscloud.com"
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
    auth_domain        = "authext-ecom.windevopscloud.com"
    auth_cert_ssm      = "/ecom-dev/acm/authext-cert-arn"
    web_client = {
      name          = "web-customers"
      scopes        = ["catalog.read", "cart.write", "order.write", "payment.write", "delivery.read"]
      callback_urls = ["https://ecom.windevopscloud.com/callback"]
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
    auth_domain        = "authint-ecom.windevopscloud.com"
    auth_cert_ssm      = "/ecom-dev/acm/authint-cert-arn"
    web_client = {
      name          = "web-staff"
      scopes        = ["backoffice.write", "inventory.write", "order.write", "delivery.write", "driver.write", "notification.write"]
      callback_urls = ["https://admin-ecom.windevopscloud.com/callback"]
      logout_urls   = ["https://admin-ecom.windevopscloud.com/"]
      token_minutes = 60
    }
    test_users = ["staff1"]
  }
}

# API Gateways (keys match istio_gateways: ext = public extapi-ecom, int = private intapi-ecom)
apigw_apis = {
  ext = {
    pool           = "customers"
    cert_ssm       = "/ecom-dev/acm/extapi-cert-arn"
    private        = false
    routes         = { catalog = "catalog.read", cart = "cart.write", order = "order.write", payment = "payment.write", delivery = "delivery.read" }
    open_routes    = ["stripe"] # POST /webhooks/stripe, no Cognito: the payment service checks the Stripe signature
    waf_rate_limit = 1000
    rate           = 50
    burst          = 100
  }
  int = {
    pool        = "staff"
    cert_ssm    = "/ecom-dev/acm/intapi-cert-arn"
    private     = true
    routes      = { backoffice = "backoffice.write", inventory = "inventory.write", order = "order.write", delivery = "delivery.write", driver = "driver.write", notification = "notification.write" }
    open_routes = []
    rate        = 50
    burst       = 100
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

# Istio Gateway objects and temporary fixed-response routes (remove an entry when the real service is deployed)
istio_gateway_selector_label = "istio"
istio_gateway_port_name      = "https"
istio_gateway_tls_mode       = "SIMPLE"
istio_smoke_routes = {
  ext = [{ prefix = "/api/catalog", status = 200, body = "ext istio ok" }]
  int = [{ prefix = "/api/order", status = 200, body = "int istio ok" }]
}
