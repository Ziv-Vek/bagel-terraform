# global

Account-wide resources shared by every environment. State: `global/terraform.tfstate` in the state bucket. How to run it: [the main README](../../README.md#run-a-layer).

`terraform.tfvars` also needs `team_cidrs`: the addresses allowed to reach staging through Cloudflare, each as a `/32`, including the VPN's exit address. It stays out of Git. The Cloudflare token (`CLOUDFLARE_API_TOKEN`) needs Zone Settings, DNS, Cache Rules, Transform Rules and Zone WAF edit rights on the zone.

## ECR repositories

`bagel/web` and `bagel/api`, one per app image (the `ecr_repositories` variable).

| Setting | Value | Why |
|---|---|---|
| Tags | Immutable | A tag such as `sha-6657d3f` always means the same image, so dev, staging and production run identical builds. |
| Scanning | Basic scanning on every push | Each pushed image gets a vulnerability report in ECR. |
| Encryption | AES256 (SSE-S3) | |
| Lifecycle | Keep every `v*` image; keep the newest 30 `sha-*` images | Releases stay available as rollback targets. The `v*` rule has the higher priority, so a release image is kept even though it also carries a `sha-*` tag. |

## TLS certificate

One ACM certificate for `bagelangle.com` and `*.bagelangle.com` (the `domain` variable). The ALBs find it by hostname.

| Setting | Value | Why |
|---|---|---|
| Validation | DNS, through one CNAME that Terraform writes in the Cloudflare zone | ACM renews the certificate by itself as long as the record exists. |
| The validation record | Not proxied | A proxied record answers with Cloudflare's addresses, so ACM would never see the CNAME. |
| One record for two names | Only the record for `bagelangle.com` is created | ACM gives `*.bagelangle.com` the same record, and Cloudflare rejects a duplicate. |
| Replacement | `create_before_destroy` | A new certificate is issued before the old one is removed, so the ALBs always have one. |

## GitHub Actions access (OIDC)

CI in the `bagel` repo gets short-lived AWS credentials; no access key is stored in GitHub.

| Piece | Setting |
|---|---|
| OIDC provider | `token.actions.githubusercontent.com`, audience `sts.amazonaws.com` |
| Role | `bagel-ci`, sessions of up to 1 hour |
| Who can assume it | Tokens from the `bagel` repo on `main`, or on a `stag_*` or `prod_*` tag |
| What it can do | Log in to ECR, and push, read and tag images in `bagel/web` and `bagel/api`. Nothing else. |

- **The subject contains IDs:** `repo:Ziv-Vek@95161526/bagel@1475464803:ref:refs/heads/main`. GitHub uses this immutable format for repositories created after July 2026. The value comes from `GET /repos/Ziv-Vek/bagel/actions/oidc/customization/sub` and is set in the `github_subject_prefix` variable. A repository that later takes the name `bagel` has a different ID, so it can't assume the role.
- **Pull requests, other branches and other tags can't assume the role,** so only code merged to `main` reaches ECR.
- **Read and tag, not only push:** promotion by tag reuses the image built from `main` instead of rebuilding it. A `stag_*` run checks the commit's images exist; a `prod_*` run adds a `v*` tag to the same image.
- **Jobs that use AWS can't run in a GitHub environment:** an environment changes the subject to `...:environment:<name>`, which the role doesn't trust.

## Cloudflare: settings, public names, caching, access

Production and staging are proxied by Cloudflare (orange cloud): Cloudflare connects to their ALBs over HTTPS, and those ALBs accept only Cloudflare's addresses (see the `network` layers). Staging is served exactly the way production is, but only to the team. dev is not proxied: its ALB accepts only allowlisted addresses.

| Setting | Value | Why |
|---|---|---|
| SSL mode | Full (strict) | Cloudflare checks the ALB's ACM certificate, so the hop to the origin is encrypted and authenticated. |
| Always Use HTTPS | On | Visitors on HTTP are redirected at the edge. |
| Minimum TLS | 1.2 | Older versions are broken. |

**Names** (CNAMEs owned by Terraform):

| Name | Points at | Proxied |
|---|---|---|
| `bagelangle.com`, `www` | `origin-prod.bagelangle.com` | Yes (Cloudflare flattens the CNAME at the apex) |
| `staging` | `origin-staging.bagelangle.com` | Yes |
| `dev` | `origin-dev.bagelangle.com` | No: through Cloudflare every visitor would arrive from Cloudflare's addresses, and dev's allowlist would mean nothing |

Each `origin-*` name is DNS-only and belongs to a cluster's external-dns, which keeps it pointing at the current ALB. A recreated ALB changes nothing here.

**Who gets through** ([`origin-lock.tf`](origin-lock.tf)):

| Control | Where | What it does |
|---|---|---|
| staging for the team only | A Cloudflare WAF custom rule | Blocks `staging.bagelangle.com` unless the visitor's address is in `team_cidrs` (in `terraform.tfvars`, out of Git: the team's addresses and the VPN's exit address). Cloudflare sees the visitor's real address, which the ALB can't. |
| Only through our zone | A Cloudflare Transform Rule plus an AWS WAF web ACL, `bagel-cloudflare-origin` | Cloudflare adds a secret `X-Origin-Verify` header to every request it proxies for this zone; the web ACL on the production and staging ALBs blocks every request without it. The security groups alone only prove a request came from Cloudflare: anyone could point their own Cloudflare zone at our ALBs and skip our rules. The secret is generated by Terraform and lives only in the encrypted state, Cloudflare and AWS WAF; the web ACL keeps no sampled requests, so the console never shows it. |

The Load Balancer Controller attaches the web ACL, because the Ingresses name it (`alb.ingress.kubernetes.io/wafv2-acl-arn`); the controller removes any web ACL its Ingresses don't name, so Terraform doesn't attach it. Cost: about $6 a month ($5 for the web ACL, $1 for its rule) plus $0.60 per million requests.

**Cache rules** (on top of Cloudflare's default, which caches pictures, CSS and JavaScript):

| Rule | Matches | Effect |
|---|---|---|
| Never cache the API | `/api` and `/api/*` | Bypass |
| Cache production and staging HTML for a minute | `/` and `*.html` on the production and staging hosts | Edge TTL 60 s; browsers follow the origin's headers |

## Outputs

| Output | Used for |
|---|---|
| `ecr_repository_urls` | Image addresses, by component |
| `ecr_registry` | The registry host, for `docker login` |
| `certificate_arn` | The validated certificate |
| `ci_role_arn` | The role GitHub Actions assumes |
| `origin_web_acl_arn` | The web ACL that admits only requests through our zone; production's and staging's Ingresses name it |
