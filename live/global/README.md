# global

Account-wide resources shared by every environment. State: `global/terraform.tfstate` in the state bucket. How to run it: [the main README](../../README.md#run-a-layer).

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

Cloudflare's edge certificate covers only the visitor's connection to Cloudflare. Between Cloudflare and the ALB, and for any name that isn't proxied, the ALB presents this certificate.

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

## Outputs

| Output | Used for |
|---|---|
| `ecr_repository_urls` | Image addresses, by component |
| `ecr_registry` | The registry host, for `docker login` |
| `certificate_arn` | The validated certificate |
| `ci_role_arn` | The role GitHub Actions assumes |
