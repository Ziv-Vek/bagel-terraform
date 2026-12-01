# dev/cluster

The dev EKS cluster, `bagel-dev`, built by [`modules/eks-cluster`](../../../modules/eks-cluster/) in the dev VPC's private subnets (read from `dev/network`'s state). State: `dev/cluster/terraform.tfstate`. How to run it: [the main README](../../../README.md#run-a-layer).

`terraform.tfvars` also needs `admin_cidrs`: the addresses allowed to reach the API's public endpoint, each as a `/32`. Include the VPN's exit address (`terraform -chdir=live/shared/vpn output -json hub`, `nat_public_ip`), so anyone connected to the VPN can run kubectl and Terraform from anywhere. It stays out of Git.

| Setting | Value | Why |
|---|---|---|
| Kubernetes | 1.37, pinned | The newest version under standard support. Upgrades are a deliberate change. |
| API endpoint | Private and public; public only from `admin_cidrs` | Nodes and pods use the private endpoint. The public one is for kubectl and Terraform from known addresses. |
| Access | Access entries only (`authentication_mode = API`); the SSO role that runs Terraform is cluster admin | No `aws-auth` ConfigMap to edit by hand. |
| Nodes | 2 on-demand `t3.medium`, one per zone, fixed size | Dev and staging carry no real traffic. Two nodes in two zones still let the apps spread and survive losing one. |
| Node access | No SSH key; IMDSv2 required, one hop | Pods can't reach the instance metadata service, so they can't borrow the node's role. |
| Add-ons (EKS-managed) | vpc-cni, kube-proxy, eks-pod-identity-agent, coredns | Installed before the nodes where it matters, so nodes start ready. |
| vpc-cni | Network policy on; prefix delegation on | Enforces the namespaces' NetworkPolicies, and raises the pod limit per node. |
| AWS access for pods | EKS Pod Identity (no IRSA, no OIDC provider) | Roles are linked to service accounts by Terraform; charts never carry role ARNs. |
| Kubernetes Secrets | Encrypted with a KMS key (7-day deletion window) | Secrets are encrypted at rest with a key we control. |
| Control plane logs | Audit only, kept 3 days | Enough to investigate, without paying for weeks of logs. |

## Use the cluster

```sh
aws eks update-kubeconfig --name bagel-dev --region us-east-1 --kubeconfig ~/.kube/bagel
export KUBECONFIG=~/.kube/bagel
kubectl get nodes
```

A separate kubeconfig file keeps this cluster out of your default one.

## Outputs

`cluster_name`, `cluster_endpoint`, `cluster_certificate_authority_data` (for `dev/platform`'s Kubernetes and Helm providers), `cluster_security_group_id`, `node_security_group_id`.
