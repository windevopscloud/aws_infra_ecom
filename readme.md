# aws_infra_ecom

Infrastructure for the ecom practice project. Account level pieces (VPC, runner, ECR repos) live in `aws_init`; this repo reads them from the `bootstrap/terraform.tfstate` outputs (`ecom_*`).

## Layout
`dev/` is the root module. `dev/dev.tfvars` is the only place for values. Each folder under `dev/` is a module.

| Module | What it builds |
|---|---|
| eks | cluster, node group (system nodes), add-ons, VPC endpoints, access entries |
| eks-tools | the ecom-tools box (SSM access into the VPC) |
| karpenter | controller and the pools general, stateful and platform |
| lbcontroller | AWS Load Balancer Controller |
| istio, istio_ingress, egress, istio_routes | Istio, the ext and int Istio ingress gateways (NLB, wildcard certificate), egress, routes to the services |
| cognito | customers and staff user pools, auth domains, app clients, test users |
| apigw | ext and int API Gateway (Cognito authorizer, CORS), public sites (grafana, admin, shop) with WAF |
| rds, redis, mongo, rabbitmq, cassandra, kafka | data stores with TLS and per-service logins |
| service_access | IAM role per service (IRSA) that reads only its own secrets |
| stripe | Secrets Manager secret for the Stripe test keys |
| observability | Prometheus, Grafana, Loki, Tempo, Alloy |

## Run
Actions > ecom-infra > plan, then apply (type `apply` in confirm). Runner label: `aws_infra_ecom-runner`. Repo secrets needed: `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`.

State: `s3://windevopscloud-terraform-bucket/ecom-dev/terraform.tfstate`.

## After an apply
- DNS: add the CNAMEs from the outputs `dns_cname_api`, `dns_cname_auth` and `dns_cname_sites` at the DNS provider. The Cognito auth domains check public DNS, so delete the old `extauth-ecom` and `intauth-ecom` CNAMEs before a rebuild.
- Stripe: put the test keys and the webhook secret into the secret `ecom/dev/stripe` (the module only creates it with a placeholder).

## Upgrade practice (1.35 > 1.36 > 1.37)
1. Pull the add-on versions for the next version: `aws eks describe-addon-versions --addon-name <name> --kubernetes-version <next> --query 'addons[0].addonVersions[0].addonVersion' --output text` for coredns, kube-proxy, vpc-cni, aws-ebs-csi-driver, aws-secrets-store-csi-driver-provider.
2. Change `eks_version` and the five `eks_addon_*` values in `dev/dev.tfvars` (one minor version at a time).
3. Plan and apply. The control plane upgrades first, then the node group rolls (one node at a time), then the add-ons.
4. Check `kubectl get nodes` and that the pods are healthy before the next minor.
