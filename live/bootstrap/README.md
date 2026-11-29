# bootstrap

Creates the S3 bucket that holds the Terraform state of every other layer. Run it once per AWS account. It keeps its own state locally, because the bucket it would need doesn't exist yet.

| Resource | Setting |
|---|---|
| Bucket | `bagel-terraform-state-<account-id>` |
| Versioning | On: every state write is kept, so a broken state can be rolled back |
| Old versions | Deleted after 90 days; unfinished uploads after 7 days |
| Encryption | SSE-S3 |
| Access | Public access blocked, ACLs disabled, plain-HTTP requests denied |
| Locking | None needed here: the other layers lock with a lock file in the bucket (`use_lockfile`), so no DynamoDB table |

## Run

```sh
cp terraform.tfvars.example terraform.tfvars   # then set your account ID
export AWS_PROFILE=<your profile>
terraform init
terraform apply
```

`aws_account_id` is a guard: the AWS provider refuses to run if the credentials belong to any other account.

The local state file (`terraform.tfstate`) stays on the machine that ran this, and Git ignores it. If it's lost, the bucket can be imported back with `terraform import`.
