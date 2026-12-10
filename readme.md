# aws_infra_ecom

Terraform for the **ecom** practice platform: nine Python services on EKS behind API Gateway, with Stripe in test mode. Account-level pieces (VPCs, runners, ECR, state bucket) live in [`aws_init`](../aws_init); this repo reads them from the `bootstrap/terraform.tfstate` outputs (`ecom_*`). The application code and Helm chart are in [`ecom_app`](../ecom_app).

| | |
|---|---|
| Region / environment | `us-east-1` / `dev` |
| Cluster | `ecom-eks-cluster`, Kubernetes 1.35 (n-2 on purpose, to practise upgrades) |
| Domain | `windevopscloud.com` (CNAMEs added by hand at the DNS provider; no Route 53 zone) |
| State | `s3://windevopscloud-terraform-bucket/ecom-dev/terraform.tfstate` |
| Runner label | `aws_infra_ecom-runner` |

`dev/` is the root module and `dev/dev.tfvars` is the only place for values. Every folder under `dev/` is a module, called from `dev/main.tf`, with its variables in `variables.tf`.

## Architecture

### Request path

Customers and staff reach the services through API Gateway. A VPC link sends the traffic to an internal NLB, which forwards it to an Istio ingress gateway pod. The Istio ingress gateway terminates TLS and routes to the service pods.

```mermaid
flowchart LR
  B["Browser"] --> D["DNS CNAMEs<br/>(Porkbun)"]
  D --> AG["API Gateway<br/>ext, int and site APIs<br/>WAF + Cognito authorizer"]
  AG -->|"VPC link"| NLB["Internal NLBs<br/>dev-ecom-ext-nlb<br/>dev-ecom-int-nlb"]
  NLB -->|"TCP 443 to 8443"| IG["Istio ingress gateways<br/>istio-ingress-ext<br/>istio-ingress-int"]
  IG -->|"HTTP 8080"| S["9 services<br/>namespace ecom"]
  S --> RDS[("RDS PostgreSQL")]
  S --> RE[("ElastiCache Redis")]
  S --> MO[("MongoDB")]
  S --> CA[("Cassandra")]
  S --> KA{{"Kafka"}}
  S --> RA{{"RabbitMQ"}}
  ST["Stripe (test)"] -->|"webhook"| AG
```

| Name | Goes to |
|---|---|
| `extsvc-ecom` | customer API (ext API, Cognito scopes `ext-api/*`) |
| `intsvc-ecom` | staff API (int API, Cognito scopes `int-api/*`) |
| `ecom` | storefront `/shop` (catalog service) |
| `admin-ecom` | staff console `/ui` (backoffice service) |
| `grafana-ecom` | Grafana |
| `extauth-ecom`, `intauth-ecom` | sign-in pages for customers and staff |

### Platform layers

```mermaid
flowchart TB
  subgraph AWS["AWS managed"]
    EKS["EKS control plane<br/>+ system node group (2 x m5.large)"]
    RDS2["RDS PostgreSQL"]
    EC["ElastiCache Redis"]
    APIGW["API Gateway + WAF"]
    COG["User pools + auth domains"]
    SM["Secrets Manager"]
    ECR["ECR (images + mirrored third-party)"]
    VPCE["VPC endpoints"]
  end
  subgraph K8S["In the cluster"]
    KARP["Karpenter pools<br/>general, stateful, platform"]
    LBC["AWS Load Balancer Controller"]
    ISTIO["istiod + Istio ingress gateways"]
    OPS["Operators: Strimzi, MongoDB, cass-operator"]
    DATA["Kafka, RabbitMQ, MongoDB, Cassandra"]
    OBS["Prometheus, Grafana, Loki, Tempo, Alloy"]
    SVC["ecom services (IRSA role each)"]
  end
  EKS --> KARP
  KARP --> DATA
  KARP --> OBS
  LBC --> ISTIO
  ISTIO --> SVC
  SVC --> SM
  SVC --> RDS2
  SVC --> EC
  VPCE --> ECR
```

## Modules

| Module | What it builds |
|---|---|
| `eks` | cluster, node group (system nodes), add-ons, VPC endpoints, security groups, access entries |
| `eks-tools` | the ecom-tools box (SSM access into the VPC) |
| `karpenter` | controller and the pools `general`, `stateful` (taint `workload=stateful`) and `platform` (taint `workload=platform`) |
| `lbcontroller` | AWS Load Balancer Controller |
| `istio`, `istio_ingress`, `egress`, `istio_routes` | istiod, the ext and int Istio ingress gateways (internal NLB, wildcard certificate from Secrets Manager), egress, routes to the services |
| `cognito` | customer and staff user pools, auth domains, app clients, test users |
| `apigw` | ext and int API Gateway (authorizer, CORS), public site APIs (shop, admin, grafana) with WAF |
| `rds`, `redis`, `mongo`, `rabbitmq`, `cassandra`, `kafka` | data stores with TLS and a login per service |
| `service_access` | IAM role per service (IRSA) that reads only its own secrets; optional SES send permission |
| `stripe` | Secrets Manager secret for the Stripe test keys |
| `observability` | Prometheus, Grafana, Loki, Tempo, Alloy |

Kubernetes namespaces: `ecom` (services), `istio-ingress-ext`, `istio-ingress-int`, `istio-system`, `kube-system` (add-ons, Karpenter, load balancer controller), `kafka`, `mongodb`, `cassandra`, `rabbitmq`, `observability`.

## Network and TLS

- Nodes run in private subnets with **restricted egress**: all to the node group, 443 to the cluster security group, 443 to the VPC endpoints (private subnet CIDRs), 443 to the S3 prefix list, UDP 123 to the time service, DNS to the VPC. Each datastore module adds its own egress and ingress rules (RDS 5432, Redis 6379).
- The NLB reaches the Istio ingress gateway pods on 8443, health check on 15021 (rule `nlb_to_gateway` in `istio_ingress`).
- VPC endpoints let nodes and pods reach AWS APIs without NAT: ECR (api and dkr), logs, STS, EKS, EC2, load balancing, Secrets Manager and SQS (list in `dev/eks/vpce.tf`), plus an S3 gateway endpoint. An `email` endpoint is added when the notification service sends customer e-mail through SES.
- Nodes allow IMDSv2 only with hop limit 1, so pods cannot read the node role. Services use IRSA.
- TLS: wildcard certificate imported into ACM for the API Gateway custom domains and stored in Secrets Manager (`ecom/dev/wildcard-tls`) for the Istio ingress gateways. Pod to datastore is TLS (RDS `force_ssl`, Redis TLS + AUTH, Mongo TLS, RabbitMQ 5671, Cassandra TLS, Kafka 9093 with client certificates). **Istio ingress gateway to service pod is plain HTTP** (open item).

## Pipelines (GitHub Actions)

| Workflow | Use |
|---|---|
| `ecom-infra-plan` | Terraform plan, uploads the saved plan. Also builds the tools AMI when the Packer files change. |
| `ecom-infra-action` | `apply` or `destroy`. `plan_run_id` is the plan run to apply, or `NA` to plan now (use `NA` for destroy). Type `apply` or `destroy` in `confirm`. |
| `import-acm-cert` | Imports the wildcard certificate into ACM and stores the ARN in SSM (`/ecom-dev/acm/extapi-cert-arn`). |
| `mirror-images` | Copies third-party images (list in `mirror/images.json`) into ECR with skopeo, single platform `linux/amd64`. Input: an image name or `all`. |

Repo secrets: `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`.

### Destroy runs in four stages

The runner reaches the AWS APIs through the VPC endpoints that `module.eks` owns. Removing them early makes waiting calls hang ("Signature expired", stalled secret deletes), and removing nodes first stalls the Helm uninstalls of the datastores. So the order matters:

```mermaid
flowchart LR
  S0["Stage 0<br/>delete Kafka, MongoDB, Cassandra resources<br/>(nodes and operators still running)"]
  S1["Stage 1<br/>node group and EKS cluster"]
  S2["Stage 2<br/>everything except the VPC endpoints<br/>and their security group"]
  S3["Stage 3<br/>VPC endpoints and the rest"]
  S0 --> S1 --> S2 --> S3
```

## First build

1. `aws_init`: apply (VPCs, runners, ECR, state). Delete the old `extauth-ecom` and `intauth-ecom` CNAMEs first on a rebuild: the auth domains check public DNS.
2. Run `import-acm-cert`, then `mirror-images` (`all`). **Images must be in ECR before any Helm release.**
3. Run `ecom-infra-plan`, review it, then `ecom-infra-action` (`apply`).
4. Add the CNAMEs from the outputs `dns_cname_api`, `dns_cname_auth` and `dns_cname_sites` at the DNS provider.
5. Put the Stripe test keys and the webhook secret into the secret `ecom/dev/stripe` (the module only creates it with a placeholder).
6. In [`ecom_app`](../ecom_app): `ci-build` (all), `db-init` (postgres, then cassandra), `deploy` (all).

If you use SES for customer e-mail, verify the sender domain in SES first (the notification service sends through the SES VPC endpoint).

## Checks

```bash
kubectl get nodes -L node-pool                      # system nodes and Karpenter pools
kubectl get nodeclaims                              # Karpenter nodes being created
kubectl get pods -A | grep -v Running               # anything not running
kubectl get svc -n istio-ingress-ext                # the NLB behind the ext Istio ingress gateway
aws apigateway get-vpc-links --query "items[].[name,status]" --output table
aws eks describe-addon --cluster-name ecom-eks-cluster --addon-name vpc-cni --query addon.configurationValues
```

## Known issues and gotchas

| Symptom | Cause | Fix |
|---|---|---|
| Observability release times out, pods `ErrImagePull` | image not mirrored yet | run `mirror-images`, `helm uninstall metrics -n observability`, apply again |
| "cannot re-use a name that is still in use" | failed Helm release left in the cluster | `helm list -A --failed`, then `helm uninstall` it |
| Cognito domain error: CNAME points to another distribution | old auth CNAMEs at the DNS provider | delete them, wait for the TTL, apply, add the new ones |
| Pod `Pending` for a long time | requests do not fit, or label/taint not known to Karpenter | `kubectl describe pod`, Karpenter log |
| Connection timeout to RDS or Redis from a pod | node security group egress rule missing | the datastore module must add it |
| Destroy hangs or fails with "Signature expired" | VPC endpoints removed too early | use the staged destroy (stage 0 to 3) |

## Upgrade practice (1.35 > 1.36 > 1.37)

1. Pull the add-on versions for the next version: `aws eks describe-addon-versions --addon-name <name> --kubernetes-version <next> --query 'addons[0].addonVersions[0].addonVersion' --output text` for coredns, kube-proxy, vpc-cni, aws-ebs-csi-driver, aws-secrets-store-csi-driver-provider.
2. Change `eks_version` and the `eks_addon_*` values in `dev/dev.tfvars` (one minor version at a time).
3. Plan and apply. The control plane upgrades first, then the node group rolls (one node at a time), then the add-ons. Karpenter nodes follow their node class.
4. Check `kubectl get nodes` and that the pods are healthy before the next minor.

## Open items

- TLS between the Istio ingress gateway and the service pods (cert-manager with a private CA, or ambient mTLS).
- Pin the Karpenter AMI (currently `al2023@latest`).
- Grafana "Pods running" panel.
