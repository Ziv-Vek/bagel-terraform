# dev/network

The dev environment's VPC, built by [`modules/network`](../../../modules/network/). State: `dev/network/terraform.tfstate` in the state bucket. How to run it: [the main README](../../../README.md#run-a-layer).

## Address plan

VPC `bagel-dev`, `10.10.0.0/16`:

| Subnet | Zone | Range | Holds |
|---|---|---|---|
| Private | `use1-az1` | `10.10.0.0/19` | Nodes, pods, internal load balancers |
| Private | `use1-az2` | `10.10.32.0/19` | Nodes, pods, internal load balancers |
| Public | `use1-az1` | `10.10.128.0/24` | The public ALB, the NAT gateway |
| Public | `use1-az2` | `10.10.129.0/24` | The public ALB |

The rest of the range is free.

| Setting | Value | Why |
|---|---|---|
| Zones | `use1-az1` and `use1-az2`, by zone ID | EKS needs two zones and doesn't support `use1-az3`. A zone name such as `us-east-1a` maps to a different zone in each account; the ID doesn't. |
| Private subnets | A `/19` per zone | Pods take VPC addresses, handed out in `/28` blocks (prefix delegation), so the private side needs most of the room. |
| NAT gateway | One, in `use1-az1` | Cost. If that zone fails, the private subnets lose outbound internet; one per zone would avoid that. |
| Subnet tags | Public: `kubernetes.io/role/elb`. Private: `kubernetes.io/role/internal-elb` | The Load Balancer Controller picks subnets by these tags, so no subnet IDs appear in Ingress annotations. |
| VPC `Name` tag | `bagel-dev` | The Load Balancer Controller finds the VPC by this tag. |
| Default security group | Kept, with no rules | Nothing gets access by landing in it by accident. |

## The ALB's security group

`bagel-dev-alb-allowlist`. dev and staging are for the team only, so the ALB they share accepts only the addresses in `alb_allowed_cidrs` (set in `terraform.tfvars`, out of Git): the team's IPs, and the VPN's exit address once the VPN exists. Anyone else's connection times out.

| Direction | Ports | Peer |
|---|---|---|
| In | 80, 443 | Each address in `alb_allowed_cidrs` |
| Out | 8080 | The VPC (the pods) |

- **Not through Cloudflare:** `dev` and `staging` are DNS-only names. Through Cloudflare's proxy, every visitor would arrive from Cloudflare's addresses, and the allowlist would mean nothing.
- **The Ingresses attach the group by its `Name` tag,** so no security group ID appears in Git.
- **Production is the opposite:** `bagel-prod-alb-public` accepts only Cloudflare's ranges (the module's `alb_cloudflare_access`), because the site is public and proxied.

## Cost

The NAT gateway costs about $0.045 an hour plus its public IP at $0.005 an hour, about $1.20 a day, plus $0.045 per GB it processes. The VPC, subnets and security group are free.

## Outputs

| Output | Used for |
|---|---|
| `vpc_id`, `vpc_cidr` | The cluster layer |
| `private_subnet_ids` | The EKS cluster and its nodes |
| `public_subnet_ids`, `public_subnet_cidrs` | The public ALB; the pods' network policies allow the ALB from these ranges |
| `nat_public_ip` | The address outbound traffic comes from |
| `allowlist_alb_security_group_name` | The Ingress annotations of dev and staging |
