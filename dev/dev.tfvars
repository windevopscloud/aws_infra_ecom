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

# system node group (Karpenter adds the rest later)
lt_desired_size   = 3
lt_max_size       = 3
lt_min_size       = 3
lt_instance_types = ["m5.large"]
lt_disk_size      = 50
lt_key_name       = null

# Karpenter (nodes beyond the 3 system nodes)
karpenter_namespace                            = "kube-system"
karpenter_service_account_name                 = "karpenter"
karpenter_chart_repository                     = "oci://public.ecr.aws/karpenter"
karpenter_version                              = "1.14.0"
karpenter_image_repository_name                = "karpenter"
karpenter_image_tag                            = "1.14.0"
karpenter_replicas                             = 1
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

# One internal NLB and gateway per entry; the hosts go into the gateway certificate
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
istio_gateway_replicas          = 1
istio_gateway_service_port      = 443
istio_gateway_target_port       = 8443
istio_gateway_health_check_port = 15021
istio_gateway_health_check_path = "/healthz/ready"
istio_gateway_tls_rsa_bits      = 2048
istio_gateway_tls_validity_hours = 8760
istio_gateway_resources = {
  requests = { cpu = "100m", memory = "128Mi" }
  limits   = { cpu = "1", memory = "512Mi" }
}

