# dev/network

The dev environment's VPC, built by [`modules/network`](../../../modules/network/). State: `dev/network/terraform.tfstate` in the state bucket. How to run it: [the main README](../../../README.md#run-a-layer).

It reads Cloudflare's IP ranges from Cloudflare's public API, so it needs no Cloudflare token.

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

## The public ALB's security group

`bagel-dev-alb-public`. The site is proxied by Cloudflare, so the ALB accepts traffic only from Cloudflare.

| Direction | Ports | Peer |
|---|---|---|
| In | 80, 443 | Prefix list `bagel-dev-cloudflare-ipv4` |
| Out | 8080 | The VPC (the pods) |

- **The prefix list holds Cloudflare's IPv4 ranges,** read from `https://api.cloudflare.com/client/v4/ips` on every plan, so a plan shows any change Cloudflare makes to them.
- **No IPv6:** the ALB is IPv4-only, so Cloudflare reaches it over IPv4.
- **The Ingresses attach the group by its `Name` tag,** so no security group ID appears in Git.

## Cost

The NAT gateway costs about $0.045 an hour plus its public IP at $0.005 an hour, about $1.20 a day, plus $0.045 per GB it processes. The VPC, subnets, security group and prefix list are free.

## Outputs

| Output | Used for |
|---|---|
| `vpc_id`, `vpc_cidr` | The cluster layer |
| `private_subnet_ids` | The EKS cluster and its nodes |
| `public_subnet_ids`, `public_subnet_cidrs` | The public ALB; the pods' network policies allow the ALB from these ranges |
| `nat_public_ip` | The address outbound traffic comes from |
| `public_alb_security_group_id`, `public_alb_security_group_name` | The Ingress annotations |
