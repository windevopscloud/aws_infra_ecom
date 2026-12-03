# ecom_infra

Infrastructure for the ecom practice project. Account level pieces (VPC, runner, ECR repos) live in `init_aws`; this repo reads them from the `bootstrap/terraform.tfstate` outputs (`ecom_*`).

## Layout
`dev/` is the root module. `dev/dev.tfvars` is the only place for values. Each folder under `dev/` is a module.

| Module | Status |
|---|---|
| eks | cluster 1.35, node group, add-ons, endpoints, access entries |
| (next) | karpenter, lbcontroller, istio, ingress/egress, edge + auth, data stores, observability |

## Run
Actions > ecom-infra > plan, then apply (type `apply` in confirm). Runner label: `runner_aws_infra_ecom`. Repo secrets needed: `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`.

State: `s3://windevopscloud-terraform-bucket/ecom-dev/terraform.tfstate`.

## Upgrade practice (1.35 > 1.36 > 1.37)
1. Pull the add-on versions for the next version: `aws eks describe-addon-versions --addon-name <name> --kubernetes-version <next> --query 'addons[0].addonVersions[0].addonVersion' --output text` for coredns, kube-proxy, vpc-cni, aws-ebs-csi-driver, aws-secrets-store-csi-driver-provider.
2. Change `eks_version` and the five `eks_addon_*` values in `dev/dev.tfvars` (one minor version at a time).
3. Plan and apply. The control plane upgrades first, then the node group rolls (one node at a time), then the add-ons.
4. Check `kubectl get nodes` and that the pods are healthy before the next minor.
