# shared/omer-access

Omer's access for the review: his AWS sign-in, and read access to both clusters. State: `shared/omer-access/terraform.tfstate`. How to run it: [the main README](../../../README.md#run-a-layer). Apply it after both clusters; destroy it before them, since its access entries live in the clusters.

`terraform.tfvars` also needs `person`: his IAM Identity Center user name, first name and last name.

| What | Value | Why |
|---|---|---|
| Sign-in | An IAM Identity Center user, `omer`, assigned the permission set `ProjectCircleReviewer` in this account | The same SSO sign-in the team uses, with MFA. No IAM users, no access keys. |
| AWS permissions | `ReadOnlyAccess`, minus secret values in Secrets Manager and the objects in the Terraform state bucket | He can open anything in the console. The state holds the VPN's private keys and the origin header's secret, so it's off limits like the secrets themselves. |
| Cluster access | An access entry on `bagel-dev` and `bagel-prod`: `AmazonEKSViewPolicy` for the whole cluster, and the group `bagel:developers` | He reads every object except Secrets. The group's RBAC in bagel-argo-configs also lets him restart and scale the apps in `dev`. The clusters' API answers only from `admin_cidrs`, which includes the VPN's exit address. |

Two more pieces live in other layers, where each kind of access is managed:

- **His VPN certificate:** `omer` in `vpn_users` in [`shared/vpn`](../vpn/), then `scripts/vpn-client-config.sh omer`.
- **His ArgoCD account, `omer`:** in both `platform` layers (`local_accounts`). It can sync dev and staging on the dev cluster, and production on the prod cluster. Its password: `scripts/argocd-account-password.sh omer`, once per cluster.

After the apply, give him a password: in the IAM Identity Center console, open the user, choose **Reset password**, then **Generate a one-time password**. He registers an MFA device the first time he signs in, at the `access_portal_url` output.
