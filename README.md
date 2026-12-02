# Bagel Angle: infrastructure

Bagel Angle is a one-page bagel shop site (nginx) which I set up for the purpose of having something to work with on the backed. It has a small API (FastAPI) for demonstration purposes, deployed to two EKS clusters through GitOps. This repo builds everything it runs on, in AWS and Cloudflare, with Terraform. **Start here:** this README covers the whole project; each repo's own README goes into its part.

| Environment | Address | Who can reach it | Runs on |
|---|---|---|---|
| production | https://bagelangle.com, https://www.bagelangle.com | Everyone, through Cloudflare | `bagel-prod` |
| staging | https://staging.bagelangle.com | VPN users and the team's home address, through Cloudflare like production | `bagel-dev` |
| dev | https://dev.bagelangle.com | VPN users and the team's home address, straight to its ALB | `bagel-dev` |
| ArgoCD UIs | https://argocd-dev.bagelangle.com, https://argocd-prod.bagelangle.com | VPN users only | each cluster |

## For Omer

Hi, everything in this README is running, and you're welcome to poke at all of it. You'll get by email:
- your AWS sign-in: the address, your user name `omer` and a one-time password;
- your ArgoCD password, for the user `omer` on both ArgoCD UIs;
- your VPN profile, `omer.ovpn`, with your own certificate. Keep it to yourself.
I will keep everything running, and tear things down only after the interview, so you can examine things freely.
I provided you with the permissions you need, but if for some reason you are missing anything - please don't hesitate, and let me know and I'll quickly resolve it.

**What you need:**
- **The [AWS VPN Client](https://aws.amazon.com/vpn/client-vpn-download/)**, or any OpenVPN client. Add `omer.ovpn` as a profile (File > Manage profiles > Add profile) and connect. Staging, dev and the ArgoCD UIs in the table above answer only over the VPN; production is public. It's a full tunnel, so all your traffic goes through AWS while you're connected: disconnect when you're done.
- **An authenticator app:** AWS asks you to set one up the first time you sign in.
- **A browser.** In AWS you get the role `ProjectCircleReviewer`: you can read everything except secret values and the Terraform state. Everything is in `us-east-1`.
- **Optional, the AWS CLI v2 and kubectl,** over the VPN. You can read every Kubernetes object except Secrets, and restart or scale the apps in the `dev` namespace:
  ```sh
  aws configure sso --profile bagel     # the sign-in address, region us-east-1
  aws eks update-kubeconfig --profile bagel --region us-east-1 --name bagel-dev
  aws eks update-kubeconfig --profile bagel --region us-east-1 --name bagel-prod
  ```
- **Optional, git and Docker with Compose** (such as Docker Desktop), to run the app locally: `docker compose up --build` in the bagel repo, then http://localhost:8080.

**Where things are:**

| What | URL | You need |
|---|---|---|
| AWS sign-in | https://d-9066664827.awsapps.com/start | your user `omer` and the authenticator app |
| The site: production | https://bagelangle.com (also https://www.bagelangle.com) | nothing, it's public |
| The site: staging | https://staging.bagelangle.com | the VPN |
| The site: dev | https://dev.bagelangle.com | the VPN |
| ArgoCD on the dev cluster (dev and staging) | https://argocd-dev.bagelangle.com | the VPN, user `omer` |
| ArgoCD on the prod cluster (production) | https://argocd-prod.bagelangle.com | the VPN, user `omer` |

Add `/api/version` to any of the sites to see which commit it runs.

**In ArgoCD** you can sync `bagel-dev` and `bagel-staging` on the dev cluster, and `bagel-production` on the prod cluster, so you can try production's manual sync yourself. Everything else is read-only.

## The four repositories

| Repo | What's in it | Owns |
|---|---|---|
| [bagel-terraform](https://github.com/Ziv-Vek/bagel-terraform) (this one) | Terraform: VPCs, EKS clusters, IAM, secrets, ArgoCD's install, Cloudflare, the VPN | Everything in AWS and Cloudflare |
| [bagel](https://github.com/Ziv-Vek/bagel) | The site and the API, their Dockerfiles, CI (build, test, scan, push) and the promotion workflow; the load test | The images |
| [bagel-helm-charts](https://github.com/Ziv-Vek/bagel-helm-charts) | One generic chart for any stateless HTTP component, and the `bagel` umbrella chart that uses it twice (web and API) | How a component is packaged |
| [bagel-argo-configs](https://github.com/Ziv-Vek/bagel-argo-configs) | What ArgoCD deploys on each cluster: add-ons, namespaces with their guardrails, and each environment's values | Everything inside the clusters |

**One owner per object, so no two tools fight over anything:**
- **Terraform** owns the foundation in AWS and Cloudflare, and installs ArgoCD with its repository credentials.
- **ArgoCD** owns every other Kubernetes object: add-ons, namespaces, apps.
- **Controllers in the clusters** own what follows from those objects: the Load Balancer Controller creates the ALBs from the Ingresses, and external-dns keeps the `origin-*` DNS records pointing at them.

## Architecture

![Bagel Angle's architecture: who reaches what, and who changes what](docs/architecture.png)

The picture is rendered from [docs/architecture.html](docs/architecture.html), its editable source; open that file in a browser to view it.

**How a change gets to production:**

1. **dev:** a push to `main` runs CI in the bagel repo: test, build each image once, scan it with Trivy, push it to ECR as `sha-<7 characters>`. CI writes that tag into dev's values in bagel-argo-configs, and ArgoCD deploys it.
2. **staging:** a `stag_*` tag (e.g. `stag_2026-12-25`) on the commit writes the same image tag into staging's values, and ArgoCD deploys it.
3. **production:** a `prod_<version>` tag (e.g. `prod_1.0.1`) first checks that the commit is on `main`, has a `stag_*` tag and is what staging runs, and stops if not. It then adds `v<version>` to the images in ECR and writes the image tag into production's values.
4. **Manual sync:** ArgoCD shows production as out of sync until the release manager syncs it. dev and staging sync on their own within about a minute (ArgoCD polls Git every 60 seconds).
5. **Rollback:** `git revert` the deploy commit in bagel-argo-configs, then sync production. Or promote an older commit again: a `stag_*` tag, then a new `prod_*` tag.

Nothing is rebuilt along the way: production runs the exact image that dev and staging ran.

## Key design decisions

| Area | Choice | Why |
|---|---|---|
| Terraform layout | Shared modules, and one small folder per environment and layer (`network`, `cluster`, `platform`), each with its own state | dev and prod are built by the same code with different values. A plan touches one layer only, and a mistake can't reach another layer's state. |
| Clusters | dev and staging share `bagel-dev` (two namespaces); production has `bagel-prod` to itself | As the brief asks. Production shares nothing with the other environments: nodes, upgrades or add-ons. |
| Cluster access | Access entries (no `aws-auth`), EKS Pod Identity (no IRSA), Kubernetes secrets encrypted with KMS, the public API endpoint open only to `admin_cidrs` | Access is managed as AWS resources, roles never appear in charts, and the API isn't open to the internet. |
| Networking | A VPC per environment across two zones; nodes and pods in private subnets; one NAT gateway per VPC | Enough to show the production pattern at demo cost. One NAT per VPC is a cost choice (see [Limitations](#limitations)). |
| Ingress | AWS Load Balancer Controller, IP targets, the ALB routes `/api` to the API; one ALB per environment's entry point; readiness gates | The ALB splits the paths, so web and API scale and fail independently. A pod gets traffic only after the ALB reports it healthy. |
| DNS | external-dns keeps `origin-*` names pointing at the ALBs; Terraform owns the public names, which point at the origins | Recreating an ALB changes nothing in Terraform or Cloudflare. Each record has exactly one owner. |
| TLS | Cloudflare's edge certificate for visitors; an ACM wildcard certificate on the ALBs; Cloudflare in Full (strict) mode; HTTP redirects to HTTPS | Encrypted and authenticated on both hops. ACM renews by itself through the DNS record Terraform keeps. |
| Edge | Production and staging go through Cloudflare (cache, TLS, WAF). Their ALBs accept only Cloudflare's addresses, and an AWS WAF accepts only requests carrying a secret header that our zone adds | Staging is served exactly the way production is. The secret header also stops anyone from reaching the ALBs through their own Cloudflare account. |
| Non-production access | dev: an allowlist on its ALB. staging: a Cloudflare rule allowing only the team's addresses. ArgoCD UIs: internal ALBs reachable only over the VPN | To secure development environments. |
| VPN | AWS Client VPN in a hub VPC peered to each environment's VPC; certificates per person (mutual TLS); full tunnel through one NAT gateway | One fixed exit address the allowlists can name. The environments stay unpeered with each other. |
| Secrets | Secrets Manager and External Secrets. One SecretStore per namespace, each assuming a role that can read only its environment's path. Secrets are mounted as files. Terraform writes the demo secret with a write-only argument | A namespace can't read another environment's secrets. A rotated secret reaches running pods without a restart. The value never enters Terraform's state. |
| GitOps | App of apps: one root per cluster, one Application per add-on, namespace and app, ordered by sync waves. dev and staging sync automatically; production by hand. ArgoCD RBAC lets developers sync dev and staging, and release managers production | Everything in the clusters is in Git and reviewed. Production changes only when someone decides it should. |
| CI/CD | GitHub Actions with OIDC (no stored AWS keys), immutable ECR tags, pinned actions; promotion by Git tags (`stag_*`, `prod_*`) with guardrails | One build per commit, the same image in every environment, and a promotion that can't skip staging. |
| Charts | One generic chart (`web-app`) with a values schema, used twice by the `bagel` umbrella; staging and production pin a chart release, dev follows `main` | Nothing app-specific is hardcoded. A chart change reaches dev first, then moves to the others deliberately. |
| Pod security | Pod Security `restricted` enforced in staging and production (`baseline` enforced in dev, with `restricted` warnings and audit); non-root, read-only root filesystem, no capabilities; default-deny network policies | Containers run with the least they need. Pods accept traffic only from the ALB, plus the load-test pods in dev and staging. |
| Nodes | 2 on-demand `t3.medium` per cluster, one per zone; VPC CNI prefix delegation | Sized from the traffic assumption, what the add-ons need, and the [load test](https://github.com/Ziv-Vek/bagel/blob/main/docs/load-test.md). On-demand: no Spot interruptions. Prefix delegation lifts `t3.medium`'s low pod limit. |
| CPU | A request, no limit | The request is the load test's steady use + 25% (at least 10m). Without a limit, a pod uses idle CPU instead of being throttled; on a busy node, CPU is shared in proportion to the requests. |
| Memory | Request = limit | The load test's peak × 1.5. Memory can't be shared like CPU, so the node never promises more than it has: a pod that outgrows it is restarted, and its neighbours aren't touched. |
| Autoscaling | HPA on CPU per pod, targeting 70% of what one pod sustained in the load test. Scales up fast (at once, doubling every 15 s), down slowly (after 5 minutes, at most half the pods a minute) | Catches a spike right away, and doesn't flap when it passes. |
| Availability | At least 2 pods per app in staging and production, spread across zones; a PodDisruptionBudget of one pod | A node, a zone or a rollout takes down at most one pod. |
| Rollouts | Rolling updates that add the new pod before removing an old one (`maxUnavailable: 0`); a 10 s pause before a pod stops, matching the ALB's deregistration delay | Deploys and scale-downs drop no requests. |
| Namespace guardrails | A ResourceQuota and default requests (LimitRange) in each namespace | dev can't starve staging on their shared cluster, and a pod without requests still gets sensible ones. |
| Image scanning | Trivy fails the build on fixable HIGH and CRITICAL vulnerabilities; base images pinned by digest | A vulnerable image never reaches ECR. It blocked one with an OpenSSL CVE before release 1.0.1. |

## Assumptions

- **Traffic:** "normal use" is 1000 requests a minute, a guess with no real data behind it. One API pod handles about 1000 requests a second, so the minimum of 2 pods per component in staging and production comes from availability, not load.
- **Team size:** a small team. Local ArgoCD accounts and one VPN certificate per person fit that; a larger team would use SSO for both.
- **One AWS account and one region** (`us-east-1`) hold every environment, separated by VPCs, clusters and IAM. A real company would give production its own account.
- **Demo sizing:** two `t3.medium` nodes per cluster, as the brief asks for demo-sized clusters.

## Limitations

- **No database:** the menu is a JSON file in the API image. A real shop would add a managed database (RDS) per environment, with its credentials through External Secrets.
- **One NAT gateway per VPC:** if its zone fails, pods in the other zone lose outbound internet access. The fix is a NAT gateway per zone, about $1 a day more each.
- **Fixed node counts:** there's no Cluster Autoscaler or Karpenter, so the HPA can only use spare CPU on the existing nodes. Production's two nodes carry about six API pods at the scale-out point.
- **dev and staging share a cluster:** an upgrade or an add-on problem there reaches both.
- **Rolling updates, also in production:** blue/green or a canary (Argo Rollouts, with metric checks from Prometheus) was considered. This app keeps no state, its versions stay compatible with each other, and production already waits for a manual sync, so the extra parts aren't justified here. With real users, production would move to one of them.
- **The VPN** has one subnet association (one zone). Its CA and keys are generated by Terraform and kept in the encrypted state instead of a private CA. Revoking a person's access means uploading a revocation list.
- **Internal names are public DNS:** `argocd-dev` and `argocd-prod` resolve for anyone, to private addresses only VPN users can reach.
- **No central logs, metrics or alerts:** metrics-server only, and the EKS audit log kept 3 days.
- **Manual steps:** the external-dns token goes into Secrets Manager by hand, and the Cloudflare tokens' IP filters list the NAT and VPN addresses, so a rebuild with new addresses means updating them. The web ACL's ARN is copied into two values files. Local ArgoCD passwords (`scripts/argocd-account-password.sh`) and Omer's first AWS password (in the Identity Center console) are set outside Terraform, so they never enter its state.
- **The `prod_*` tag rule** (only release managers may push such tags) needs a GitHub ruleset, which private repos on the free plan don't have. Until then, the workflow's guardrails are the only check.

## Plain Terraform instead of Terragrunt

I used Terraform (following our conversation). The layout still gives:
- **DRY:** the logic lives in shared modules; each environment's folder only passes its values.
- **Separate state per layer:** each folder has its own state key, and the shared backend settings are written once (`live/backend.hcl`).
- **Explicit dependencies:** a layer reads the previous one's outputs through `terraform_remote_state`.

## Layers

One folder per layer under `live/`, each with its own state, applied in this order:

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
| 9 | [`live/shared/omer-access`](live/shared/omer-access/) | Omer's access for the review: his IAM Identity Center user, a read-only permission set (no secret values, no Terraform state), and read access to both clusters | `shared/omer-access/terraform.tfstate` |

Each layer has its own state, so a change in one can't touch another, and a plan shows only what that layer owns.

A few steps between layers are done once, by hand:
- **After `global`:** set the bagel repo's `AWS_ROLE_ARN` variable to the `ci_role_arn` output, and put the `origin_web_acl_arn` output into `values-staging.yaml` and `values-production.yaml` in bagel-argo-configs (`alb.ingress.kubernetes.io/wafv2-acl-arn`).
- **After each `platform`:** put the `bagel-external-dns` Cloudflare token into `<cluster>/external-dns/cloudflare-token` in Secrets Manager, add the cluster's NAT address to that token's IP filter, and start ArgoCD with `kubectl apply -f argo/<dev|prod>-root.yaml` from bagel-argo-configs.
- **After `shared/vpn`:** write each person's VPN profile with `scripts/vpn-client-config.sh <user>`, and add the VPN's exit address to both clusters' `admin_cidrs`, to `team_cidrs` in `global`, and to the `bagel-terraform` token's IP filter.
- **For CI:** the bagel repo needs the secret `ARGO_CONFIGS_DEPLOY_KEY` (a deploy key with write access to bagel-argo-configs), and bagel-argo-configs needs `HELM_CHARTS_DEPLOY_KEY` (a read-only deploy key on bagel-helm-charts).

## Modules

Environment layers call shared modules from `modules/`, so dev and prod are built by the same code with different values.

| Module | Builds | Used by |
|---|---|---|
| [`modules/network`](modules/network/) | A VPC across two zones ([terraform-aws-modules/vpc](https://registry.terraform.io/modules/terraform-aws-modules/vpc/aws) 6.9.0), one NAT gateway, and the internet-facing ALBs' security groups: open only to Cloudflare (production, staging), only to an allowlist of addresses (dev), or both kinds side by side | `live/<env>/network` |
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

Requires an AWS account with an IAM Identity Center (SSO) profile that can administer it and at least 10 on-demand standard vCPUs of quota in `us-east-1`; a Cloudflare account holding the zone, with two tokens limited to the zone and to known addresses: `bagel-terraform` (rights in [`live/global`'s README](live/global/README.md)) and `bagel-external-dns` (DNS Edit only, for the clusters); and Terraform 1.11 or later, the AWS CLI v2, kubectl, Helm, `gh`, jq and [tflint](https://github.com/terraform-linters/tflint).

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
- `live/global` also manages Cloudflare, so it needs `CLOUDFLARE_API_TOKEN`: a token limited to the zone (the rights it needs are in [its README](live/global/README.md)).
- The `network` layers read Cloudflare's IP ranges from its public API and need no token.
- The `cluster` layers also need `admin_cidrs` in `terraform.tfvars`: the addresses allowed to reach the cluster's public API endpoint, including the VPN's exit address. `live/dev/network` needs `alb_allowed_cidrs`: the addresses allowed to reach dev and staging (the VPN's exit address is added by `live/dev/vpn-link`).
- The `platform` layers talk to the cluster and to GitHub: run them from an address in `admin_cidrs`, with `GITHUB_TOKEN` set (for example `export GITHUB_TOKEN=$(gh auth token)`). After the first apply, apply the cluster's root Application from `bagel-argo-configs` (see `live/dev/platform`).
- In PowerShell, quote the flag: `terraform init "-backend-config=../backend.hcl"`.
- The AWS provider is a large download. Set `TF_PLUGIN_CACHE_DIR` to a folder (for example `~/.terraform.d/plugin-cache`) so all layers share one copy.

## Destroy an environment

```sh
scripts/destroy-env.sh dev     # or prod
```

The order matters. The script first deletes everything that owns an Ingress (the bagel apps and ArgoCD's UI), while the Load Balancer Controller and external-dns still run, so they remove the ALBs, their target groups and the DNS records. It waits for all of the environment's ALBs to be gone (dev has three: dev's, staging's and ArgoCD's; prod has two), then runs `terraform destroy` on `vpn-link`, `platform`, `cluster` and `network`. It asks you to type the cluster name first. The VPN itself (`live/shared/vpn`) serves both environments and is destroyed on its own, after both `vpn-link` layers. `live/shared/omer-access` goes first, before either cluster: its access entries live in both.

## Checks

```sh
terraform fmt -check -recursive
terraform -chdir=live/<layer> validate
tflint --recursive --config "$PWD/.tflint.hcl"
```

`validate` runs per layer, after its `init`. `.tflint.hcl` enables the recommended Terraform rules and the AWS ruleset.
