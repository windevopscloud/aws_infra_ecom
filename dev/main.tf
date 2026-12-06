# Include all modules

module "eks" {
  source = "./eks"

  environment                 = var.environment
  aws_region                  = var.aws_region
  eks_cluster_name            = var.eks_cluster_name
  eks_version                 = var.eks_version
  eks_addon_coredns           = var.eks_addon_coredns
  eks_addon_kube_proxy        = var.eks_addon_kube_proxy
  eks_addon_vpc_cni           = var.eks_addon_vpc_cni
  eks_addon_ebs_csi_driver    = var.eks_addon_ebs_csi_driver
  eks_addon_secrets_store_csi = var.eks_addon_secrets_store_csi
  eks_addon_metrics_server    = var.eks_addon_metrics_server

  secrets_store_csi_sync_secret            = var.secrets_store_csi_sync_secret
  secrets_store_csi_rotation_enabled       = var.secrets_store_csi_rotation_enabled
  secrets_store_csi_rotation_poll_interval = var.secrets_store_csi_rotation_poll_interval
  vpc_id                                   = local.vpc_id
  vpc_cidr                                 = local.vpc_cidr
  private_subnets                          = local.private_subnets
  private_subnet_cidrs                     = local.private_subnet_cidrs
  runner_security_group_id                 = local.runner_sg_id
  runner_role_name                         = local.runner_role_name
  lt_desired_size                          = var.lt_desired_size
  lt_max_size                              = var.lt_max_size
  lt_min_size                              = var.lt_min_size
  lt_instance_types                        = var.lt_instance_types
  lt_disk_size                             = var.lt_disk_size
  lt_key_name                              = var.lt_key_name
  log_retention_days                       = var.eks_log_retention_days
  imds_hop_limit                           = var.imds_hop_limit
  vpc_cni_network_policy                   = var.eks_vpc_cni_network_policy

  tags = {
    Environment = "ecom-${var.environment}"
    Terraform   = "true"
  }
}

# In-VPC box that runs deploy scripts (same pattern as infra_aws: runner -> S3 bundle -> SSM -> apply.sh)
module "tools" {
  source = "./eks-tools"

  environment               = var.environment
  aws_region                = var.aws_region
  cluster_name              = module.eks.cluster_name
  cluster_security_group_id = module.eks.cluster_security_group_id
  s3_prefix_list_id         = module.eks.s3_prefix_list_id
  vpc_id                    = local.vpc_id
  private_subnets           = local.private_subnets
  private_subnet_cidrs      = local.private_subnet_cidrs
  runner_role_name          = local.runner_role_name

  tags = {
    Environment = "ecom-${var.environment}"
    Terraform   = "true"
  }
}

# Nodes beyond the 3 managed ones: pools are defined in var.karpenter_nodepools (general, stateful, platform)
module "karpenter" {
  source = "./karpenter"

  environment            = var.environment
  aws_region             = var.aws_region
  cluster_name           = module.eks.cluster_name
  cluster_endpoint       = module.eks.cluster_endpoint
  oidc_provider_arn      = module.eks.oidc_provider_arn
  oidc_provider_url      = module.eks.oidc_provider_url
  node_role_name         = module.eks.node_role_name
  node_role_arn          = module.eks.node_role_arn
  node_security_group_id = module.eks.node_security_group_id
  subnet_ids             = local.private_subnets

  namespace                            = var.karpenter_namespace
  service_account_name                 = var.karpenter_service_account_name
  chart_repository                     = var.karpenter_chart_repository
  karpenter_version                    = var.karpenter_version
  karpenter_image_repository_name      = var.karpenter_image_repository_name
  karpenter_image_tag                  = var.karpenter_image_tag
  replicas                             = var.karpenter_replicas
  controller_resources                 = var.karpenter_controller_resources
  isolated_vpc                         = var.karpenter_isolated_vpc
  helm_timeout                         = var.karpenter_helm_timeout
  interruption_queue_retention_seconds = var.karpenter_interruption_queue_retention_seconds
  ami_alias                            = var.karpenter_ami_alias
  imds_hop_limit                       = var.imds_hop_limit
  node_volume_size                     = var.karpenter_node_volume_size
  nodepools                            = var.karpenter_nodepools

  tags = {
    Environment = "ecom-${var.environment}"
    Terraform   = "true"
  }

  # nodes must exist to host the controller; the karpenter image must already be mirrored into ECR
  depends_on = [module.eks]
}

# Creates AWS load balancers (NLB/ALB) from Service and Ingress objects
module "lbcontroller" {
  source = "./lbcontroller"

  environment        = var.environment
  aws_region         = var.aws_region
  cluster_name       = module.eks.cluster_name
  oidc_provider_arn  = module.eks.oidc_provider_arn
  oidc_provider_url  = module.eks.oidc_provider_url
  vpc_id             = local.vpc_id
  private_subnet_ids = local.private_subnets

  namespace             = var.lbc_namespace
  service_account_name  = var.lbc_service_account_name
  chart_repository      = var.lbc_chart_repository
  chart_version         = var.lbc_chart_version
  image_repository_name = var.lbc_image_repository_name
  image_tag             = var.lbc_image_tag
  replicas              = var.lbc_replicas
  enable_shield         = var.lbc_enable_shield
  enable_waf            = var.lbc_enable_waf
  enable_wafv2          = var.lbc_enable_wafv2
  helm_timeout          = var.lbc_helm_timeout

  tags = {
    Environment = "ecom-${var.environment}"
    Terraform   = "true"
  }

  # nodes must exist to host the controller; its image must already be mirrored into ECR
  depends_on = [module.eks]
}

# Istio control plane. Istio is used for ingress only: no sidecars in the app namespaces
module "istio" {
  source = "./istio"

  environment       = var.environment
  aws_region        = var.aws_region
  oidc_provider_arn = module.eks.oidc_provider_arn

  namespace           = var.istio_namespace
  chart_repository    = var.istio_chart_repository
  istio_version       = var.istio_version
  replicas            = var.istio_replicas
  autoscale_enabled   = var.istio_autoscale_enabled
  resources           = var.istio_resources
  access_log_file     = var.istio_access_log_file
  access_log_encoding = var.istio_access_log_encoding
  helm_wait           = var.istio_helm_wait
  helm_timeout        = var.istio_helm_timeout

  # nodes must exist to host istiod; the pilot and proxyv2 images must already be mirrored into ECR
  # the AWS Load Balancer Controller webhook intercepts every Service creation, so it must be running first
  depends_on = [module.eks, module.lbcontroller]
}

# The load balancer controller must exist, or the Istio ingress gateway Services never get an NLB;
# module.eks carries the Secrets Store CSI add-on (with syncSecret) the gateway pods mount
resource "terraform_data" "istio_ingress_prerequisites" {
  depends_on = [module.lbcontroller, module.eks]
}

# Internal NLB (created by the load balancer controller) plus an Istio gateway for each entry in var.istio_gateways
module "istio_ingress" {
  source = "./istio_ingress"

  environment            = var.environment
  aws_region             = var.aws_region
  cluster_name           = module.eks.cluster_name
  oidc_provider_arn      = module.eks.oidc_provider_arn
  oidc_provider_url      = module.eks.oidc_provider_url
  private_subnet_ids     = local.private_subnets
  node_security_group_id = module.eks.node_security_group_id
  istiod_id              = module.istio.istiod_id

  chart_repository  = var.istio_chart_repository
  istio_version     = var.istio_version
  gateways          = var.istio_gateways
  replicas          = var.istio_gateway_replicas
  resources         = var.istio_gateway_resources
  service_port      = var.istio_gateway_service_port
  target_port       = var.istio_gateway_target_port
  health_check_port = var.istio_gateway_health_check_port
  health_check_path = var.istio_gateway_health_check_path
  helm_wait         = var.istio_helm_wait
  helm_timeout      = var.istio_helm_timeout

  # certificate from Secrets Manager, mounted through the Secrets Store CSI driver
  tls_secret_name          = var.istio_gateway_tls_secret_name
  tls_json_certificate_key = var.istio_gateway_tls_json_certificate_key
  tls_json_private_key_key = var.istio_gateway_tls_json_private_key_key
  tls_secret_suffix        = var.istio_gateway_tls_secret_suffix
  tls_mount_path           = var.istio_gateway_tls_mount_path

  tags = {
    Environment = "ecom-${var.environment}"
    Terraform   = "true"
  }

  # ordering through a value, not a module-level depends_on (which defers every data lookup in the module)
  prerequisites_id = terraform_data.istio_ingress_prerequisites.id
}

# Outbound internet from the pods through the NAT gateway (Stripe, Cognito token calls)
module "egress" {
  source = "./egress"

  node_security_group_id = module.eks.node_security_group_id
  rules                  = var.node_egress_rules
}

# Customer and staff user pools
module "cognito" {
  source = "./cognito"

  environment          = var.environment
  aws_region           = var.aws_region
  ssm_prefix           = var.cognito_ssm_prefix
  secret_prefix        = var.cognito_secret_prefix
  test_password_length = var.cognito_test_password_length
  pools                = var.cognito_pools

  tags = {
    Environment = "ecom-${var.environment}"
    Terraform   = "true"
  }
}

locals {
  # host and NLB name come from the Istio ingress gateway entry with the same key (ext, int)
  apigw_apis = {
    for k, a in var.apigw_apis : k => merge(a, {
      host     = var.istio_gateways[k].host
      nlb_name = var.istio_gateways[k].nlb_name
    })
  }

  # public sites without Cognito (Grafana): the upstream host is the Istio ingress gateway named by gateway
  apigw_sites = {
    for k, s in var.apigw_sites : k => merge(s, {
      upstream_host = var.istio_gateways[s.gateway].host
    })
  }
}

# Ordering only: the API Gateway module waits for the Istio ingress gateways
resource "terraform_data" "apigw_prerequisites" {
  depends_on = [module.istio_ingress]
}

# Public (extsvc-ecom) and private (intsvc-ecom) API Gateways in front of the Istio ingress gateway NLBs
module "apigw" {
  source = "./apigw"

  environment         = var.environment
  vpc_id              = local.vpc_id
  private_subnet_ids  = local.private_subnets
  pool_arns           = module.cognito.pool_arns
  resource_server_ids = module.cognito.resource_server_ids
  apis                = local.apigw_apis
  sites               = local.apigw_sites

  api_base_path               = var.apigw_api_base_path
  open_base_path              = var.apigw_open_base_path
  stage_name                  = var.apigw_stage_name
  security_policy             = var.apigw_security_policy
  endpoint_access_mode        = var.apigw_endpoint_access_mode
  private_api_ip_address_type = var.apigw_private_api_ip_address_type
  insecure_skip_verification  = var.apigw_insecure_skip_verification
  nlb_wait_attempts           = var.apigw_nlb_wait_attempts
  nlb_wait_interval_seconds   = var.apigw_nlb_wait_interval_seconds
  waf_managed_rule_group      = var.apigw_waf_managed_rule_group

  tags = {
    Environment = "ecom-${var.environment}"
    Terraform   = "true"
  }

  # the NLBs only exist once the Istio ingress gateway Services are created
  istio_ingress_id = terraform_data.apigw_prerequisites.id
}

# Gateway objects and temporary smoke routes for the Istio ingress gateways
module "istio_routes" {
  source = "./istio_routes"

  gateways           = var.istio_gateways
  gateway_namespaces = module.istio_ingress.gateway_namespaces
  tls_secret_names   = module.istio_ingress.tls_secret_names
  selector_label     = var.istio_gateway_selector_label
  target_port        = var.istio_gateway_target_port
  port_name          = var.istio_gateway_port_name
  tls_mode           = var.istio_gateway_tls_mode
  smoke_routes       = var.istio_smoke_routes
  service_routes     = var.istio_service_routes
  helm_timeout       = var.istio_helm_timeout

  # the namespaces and the Istio ingress gateways must exist before the Gateway and VirtualService objects
  depends_on = [module.istio_ingress]
}

# Kafka (Strimzi operator, KRaft, TLS-only listener, one KafkaUser per service). Images must be mirrored first (mirror-images workflow)
module "kafka" {
  source = "./kafka"

  aws_region    = var.aws_region
  namespace     = var.kafka_namespace
  operator      = var.kafka_operator
  storage_class = var.kafka_storage_class
  cluster       = var.kafka_cluster
  topics        = var.kafka_topics
  users         = var.kafka_users

  # nodes and the EBS CSI driver must exist; the operator and Kafka images must already be in ECR
  # the AWS Load Balancer Controller webhook intercepts every Service creation, so it must be running first
  depends_on = [module.eks, module.lbcontroller]
}

# PostgreSQL for the services that need a relational database (TLS required, password kept in Secrets Manager)
module "rds" {
  source = "./rds"

  environment             = var.environment
  vpc_id                  = local.vpc_id
  subnet_ids              = local.private_subnets
  allowed_security_groups = { eks_nodes = module.eks.node_security_group_id }
  config                  = var.rds_config
  access                  = var.postgres_access
  users                   = var.postgres_users

  tags = {
    Environment = "ecom-${var.environment}"
    Terraform   = "true"
  }
}

# Managed Redis (ElastiCache) with TLS and an AUTH token kept in Secrets Manager
module "redis" {
  source = "./redis"

  environment             = var.environment
  vpc_id                  = local.vpc_id
  subnet_ids              = local.private_subnets
  allowed_security_groups = { eks_nodes = module.eks.node_security_group_id }
  config                  = var.redis_config

  tags = {
    Environment = "ecom-${var.environment}"
    Terraform   = "true"
  }
}

# MongoDB replica set in EKS (Community Operator, TLS only, SCRAM users with passwords in Secrets Manager). Images must be mirrored first (mirror-images workflow)
module "mongo" {
  source = "./mongo"

  aws_region    = var.aws_region
  namespace     = var.mongo_namespace
  operator      = var.mongo_operator
  storage_class = var.mongo_storage_class
  cluster       = var.mongo_cluster
  users         = var.mongo_users

  # nodes and the EBS CSI driver must exist; the MongoDB images must already be in ECR
  # the AWS Load Balancer Controller webhook intercepts every Service creation, so it must be running first
  depends_on = [module.eks, module.lbcontroller]
}

# RabbitMQ cluster in EKS (Cluster Operator, TLS only, one user per service with passwords in Secrets Manager). Images must be mirrored first (mirror-images workflow)
module "rabbitmq" {
  source = "./rabbitmq"

  aws_region    = var.aws_region
  namespace     = var.rabbitmq_namespace
  operator      = var.rabbitmq_operator
  storage_class = var.rabbitmq_storage_class
  cluster       = var.rabbitmq_cluster
  users         = var.rabbitmq_users

  # nodes and the EBS CSI driver must exist; the RabbitMQ images must already be in ECR
  # the AWS Load Balancer Controller webhook intercepts every Service creation, so it must be running first
  depends_on = [module.eks, module.lbcontroller]
}

# Cassandra in EKS (K8ssandra cass-operator, client TLS only, password login per service with passwords in Secrets Manager). Images must be mirrored first (mirror-images workflow)
module "cassandra" {
  source = "./cassandra"

  aws_region    = var.aws_region
  namespace     = var.cassandra_namespace
  operator      = var.cassandra_operator
  storage_class = var.cassandra_storage_class
  cluster       = var.cassandra_cluster
  users         = var.cassandra_users

  # nodes and the EBS CSI driver must exist; the Cassandra images must already be in ECR
  # the AWS Load Balancer Controller webhook intercepts every Service creation, so it must be running first
  depends_on = [module.eks, module.lbcontroller]
}

# One IAM role per service so its pods read only their own datastore secrets (IRSA); the deploy workflow attaches the role to the service account
module "service_access" {
  source = "./service_access"

  aws_region        = var.aws_region
  cluster_name      = module.eks.cluster_name
  oidc_provider_arn = module.eks.oidc_provider_arn
  oidc_provider_url = module.eks.oidc_provider_url
  namespace         = var.service_access_namespace
  services          = var.service_access

  tags = {
    Environment = "ecom-${var.environment}"
    Terraform   = "true"
  }
}

# Stripe test keys (secret only; the payment service reads it through its IAM role)
module "stripe" {
  source = "./stripe"

  config = var.stripe

  tags = {
    Environment = "ecom-${var.environment}"
    Terraform   = "true"
  }
}

# Metrics: Prometheus, kube-state-metrics, node-exporter and Grafana on the stateful node. Images must be mirrored first (mirror-images workflow)
module "observability" {
  source = "./observability"

  aws_region    = var.aws_region
  namespace     = var.observability_namespace
  storage_class = var.observability_storage_class
  stack         = var.observability_stack

  # nodes, the EBS CSI driver and Karpenter (which creates the stateful node) must exist; the images must already be in ECR
  depends_on = [module.eks, module.karpenter]
}
