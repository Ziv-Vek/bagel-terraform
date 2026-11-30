# bagel-terraform

Terraform for Bagel Angle's AWS infrastructure. Plain Terraform: one folder per layer under `live/`, each with its own state, applied in order.

## Layers

| Order | Layer | Creates | State |
|---|---|---|---|
| 1 | [`live/bootstrap`](live/bootstrap/) | The S3 bucket that holds every other layer's state | Local, where it was applied |
| 2 | [`live/global`](live/global/) | Account-wide resources shared by all environments: the ECR repositories, the GitHub OIDC provider with the CI role, and the TLS certificate | `global/terraform.tfstate` in the state bucket |

Each layer has its own state, so a change in one can't touch another, and a plan shows only what that layer owns.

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
- In PowerShell, quote the flag: `terraform init "-backend-config=../backend.hcl"`.
- The AWS provider is a large download. Set `TF_PLUGIN_CACHE_DIR` to a folder (for example `~/.terraform.d/plugin-cache`) so all layers share one copy.

## Checks

```sh
terraform fmt -check -recursive
terraform -chdir=live/global validate
tflint --recursive --config "$PWD/.tflint.hcl"
```

`validate` runs per layer, after its `init`. `.tflint.hcl` enables the recommended Terraform rules and the AWS ruleset.

## Related repos

| Repo | What's in it |
|---|---|
| [bagel](https://github.com/Ziv-Vek/bagel) | The app and its Docker images |
| [bagel-helm-charts](https://github.com/Ziv-Vek/bagel-helm-charts) | The Helm charts |
| [bagel-argo-configs](https://github.com/Ziv-Vek/bagel-argo-configs) | What ArgoCD deploys to each environment |
