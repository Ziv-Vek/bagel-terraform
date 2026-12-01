# bagel-terraform

Terraform for Bagel Angle's AWS infrastructure. Plain Terraform: one folder per layer under `live/`, each with its own state, applied in order.

## Layers

| Order | Layer | Creates | State |
|---|---|---|---|
| 1 | [`live/bootstrap`](live/bootstrap/) | The S3 bucket that holds every other layer's state | Local, where it was applied |
| 2 | [`live/global`](live/global/) | Account-wide resources shared by all environments: the ECR repositories, the GitHub OIDC provider with the CI role, the TLS certificate, the Cloudflare zone settings, cache and firewall rules and public DNS names, and the origin lock (a secret header from Cloudflare, checked by an AWS WAF on the proxied ALBs) | `global/terraform.tfstate` in the state bucket |
| 3 | [`live/dev/network`](live/dev/network/) | The dev VPC: subnets in two zones, one NAT gateway, and two ALB security groups: allowlisted addresses only (dev) and Cloudflare only (staging) | `dev/network/terraform.tfstate` |
| 4 | [`live/dev/cluster`](live/dev/cluster/) | The dev EKS cluster `bagel-dev`: 2 on-demand nodes, EKS-managed add-ons, KMS-encrypted secrets | `dev/cluster/terraform.tfstate` |
| 5 | [`live/dev/platform`](live/dev/platform/) | The add-ons' AWS roles, the dev and staging secrets, and ArgoCD with its repo access | `dev/platform/terraform.tfstate` |
| 6 | [`live/prod/network`](live/prod/network/), [`cluster`](live/prod/cluster/), [`platform`](live/prod/platform/) | The same for production: VPC `10.20.0.0/16`, cluster `bagel-prod` on 2 on-demand nodes, production's secrets and ArgoCD | `prod/<layer>/terraform.tfstate` |
| 7 | [`live/shared/vpn`](live/shared/vpn/) | The team VPN: a small hub VPC with an AWS Client VPN endpoint (mutual TLS, one certificate per person) and the NAT gateway VPN users leave through | `shared/vpn/terraform.tfstate` |
| 8 | [`live/dev/vpn-link`](live/dev/vpn-link/), [`live/prod/vpn-link`](live/prod/vpn-link/) | Each environment's link to the VPN: peering, routes, and the internal ALB's security group (ArgoCD's UI). dev's also allowlists the VPN's exit address for dev and staging | `<env>/vpn-link/terraform.tfstate` |

Each layer has its own state, so a change in one can't touch another, and a plan shows only what that layer owns.

## Modules

Environment layers call shared modules from `modules/`, so dev and prod are built by the same code with different values.

| Module | Builds | Used by |
|---|---|---|
| [`modules/network`](modules/network/) | A VPC across two zones ([terraform-aws-modules/vpc](https://registry.terraform.io/modules/terraform-aws-modules/vpc/aws) 6.9.0), one NAT gateway, and the ALB security group: open only to Cloudflare (production) or only to an allowlist of addresses (dev and staging) | `live/<env>/network` |
| [`modules/eks-cluster`](modules/eks-cluster/) | An EKS cluster ([terraform-aws-modules/eks](https://registry.terraform.io/modules/terraform-aws-modules/eks/aws) 21.30.2) with one managed node group, access entries, Pod Identity and KMS encryption | `live/<env>/cluster` |
| [`modules/addon-iam`](modules/addon-iam/) | Pod Identity roles for the Load Balancer Controller and External Secrets, and one read-only role per secret path | `live/<env>/platform` |
| [`modules/app-secrets`](modules/app-secrets/) | The demo secret per environment (write-only, never in state) and the entry for external-dns's Cloudflare token | `live/<env>/platform` |
| [`modules/argocd-bootstrap`](modules/argocd-bootstrap/) | ArgoCD from its Helm chart, with its settings and RBAC, a read-only deploy key per repository, and optionally its UI on an internal ALB | `live/<env>/platform` |
| [`modules/vpn-hub`](modules/vpn-hub/) | The hub VPC, its NAT gateway, the Client VPN endpoint and the certificates | `live/shared/vpn` |
| [`modules/vpn-spoke`](modules/vpn-spoke/) | One environment's peering to the hub, the routes and VPN authorization, and the internal ALB's security group | `live/<env>/vpn-link` |

## Conventions

| What | How | Why |
|---|---|---|
| State | One S3 bucket. Each layer's `backend.tf` sets only its `key`; the shared settings (bucket, region, encryption, locking) are in `live/backend.hcl`. | Backend blocks can't use variables, so the shared part is written once and passed to `terraform init`. |
| Locking | A lock file next to the state in S3 (`use_lockfile`) | No DynamoDB table to create and pay for. |
| Account guard | Every layer requires `aws_account_id` and sets `allowed_account_ids` | Terraform refuses to run with credentials for any other account. |
| Variables | `terraform.tfvars` is git-ignored; each layer commits a `terraform.tfvars.example` | Account-specific values stay out of Git. |
| Versions | Terraform `>= 1.11, < 2.0`, AWS provider `~> 6.74`. `.terraform.lock.hcl` is committed with checksums for Linux, macOS and Windows. | The same provider build runs everywhere. |
| Tags | Every resource gets `Project`, `ManagedBy`, `Repository` and `Layer` through the provider's `default_tags` | Any resource in the console shows where it's managed. |
| Applying | `terraform plan -out=tfplan`, then `terraform apply tfplan` | What's applied is exactly the plan that was reviewed. |
| Credentials | People use IAM Identity Center (SSO) profiles; GitHub Actions uses OIDC. No long-lived AWS access keys. The Cloudflare token comes from the `CLOUDFLARE_API_TOKEN` environment variable. | Nothing permanent to leak or rotate on the AWS side, and no token in any file Terraform reads. |

## Run a layer

Requires Terraform 1.11 or later, the AWS CLI v2 with an SSO profile, and [tflint](https://github.com/terraform-linters/tflint).

```sh
aws sso login --profile <profile>
export AWS_PROFILE=<profile>

cd live/global
cp terraform.tfvars.example terraform.tfvars    # then set your account ID
terraform init -backend-config=../backend.hcl
terraform plan -out=tfplan
terraform apply tfplan
```

- `live/bootstrap` has no backend, so it runs without `-backend-config` (see [its README](live/bootstrap/README.md)).
- `live/global` also writes DNS records, so it needs `CLOUDFLARE_API_TOKEN`: a Cloudflare API token limited to the zone, with Zone Read and DNS Edit.
- The `network` layers read Cloudflare's IP ranges from its public API and need no token.
- The `cluster` layers also need `admin_cidrs` in `terraform.tfvars`: the addresses allowed to reach the cluster's public API endpoint, including the VPN's exit address. `live/dev/network` needs `alb_allowed_cidrs`: the addresses allowed to reach dev and staging (the VPN's exit address is added by `live/dev/vpn-link`).
- The `platform` layers talk to the cluster and to GitHub: run them from an address in `admin_cidrs`, with `GITHUB_TOKEN` set (for example `export GITHUB_TOKEN=$(gh auth token)`). After the first apply, apply the cluster's root Application from `bagel-argo-configs` (see `live/dev/platform`).
- In PowerShell, quote the flag: `terraform init "-backend-config=../backend.hcl"`.
- The AWS provider is a large download. Set `TF_PLUGIN_CACHE_DIR` to a folder (for example `~/.terraform.d/plugin-cache`) so all layers share one copy.

## Destroy an environment

```sh
scripts/destroy-env.sh dev     # or prod
```

The order matters. The script first deletes everything that owns an Ingress (the bagel apps and ArgoCD's UI), while the Load Balancer Controller and external-dns still run, so they remove the ALBs, their target groups and the DNS records. It waits for both ALBs to be gone, then runs `terraform destroy` on `vpn-link`, `platform`, `cluster` and `network`. It asks you to type the cluster name first. The VPN itself (`live/shared/vpn`) serves both environments and is destroyed on its own, after both `vpn-link` layers.

## Checks

```sh
terraform fmt -check -recursive
terraform -chdir=live/<layer> validate
tflint --recursive --config "$PWD/.tflint.hcl"
```

`validate` runs per layer, after its `init`. `.tflint.hcl` enables the recommended Terraform rules and the AWS ruleset.

## Related repos

| Repo | What's in it |
|---|---|
| [bagel](https://github.com/Ziv-Vek/bagel) | The app and its Docker images |
| [bagel-helm-charts](https://github.com/Ziv-Vek/bagel-helm-charts) | The Helm charts |
| [bagel-argo-configs](https://github.com/Ziv-Vek/bagel-argo-configs) | What ArgoCD deploys to each environment |
