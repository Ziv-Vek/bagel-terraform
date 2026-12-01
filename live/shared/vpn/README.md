# shared/vpn

The team's way into everything that isn't public: one AWS Client VPN endpoint in a small "hub" VPC, built by [`modules/vpn-hub`](../../../modules/vpn-hub/). Each environment links itself to the hub with its own `vpn-link` layer. State: `shared/vpn/terraform.tfstate`. How to run it: [the main README](../../../README.md#run-a-layer). Apply it after both environments, and before their `vpn-link` layers.

`terraform.tfvars` also needs `vpn_users`: the people who get a client certificate, one each.

```
                                   ┌── peering ──► dev VPC 10.10/16:  ArgoCD UI (internal ALB)
VPN user ══ Client VPN ══► hub VPC ┤
          10.100.0.0/22  10.30/16  └── peering ──► prod VPC 10.20/16: ArgoCD UI (internal ALB)
                            │
                            └── NAT gateway ──► internet: dev (allowlisted), staging (allowed by Cloudflare), the rest
```

| Setting | Value | Why |
|---|---|---|
| Hub VPC | `10.30.0.0/16`: an endpoint subnet and a public subnet in `use1-az1` | Holds only the VPN. No nodes. |
| Client addresses | `10.100.0.0/22` | Mustn't overlap any VPC or the users' home networks. |
| Authentication | Mutual TLS: our own CA, a server certificate imported into ACM, one client certificate per person | No passwords. One person's access is removed by revoking their certificate. |
| Tunnel | **Full tunnel**, through the hub's NAT gateway | VPN users always leave AWS from one address, which dev's ALB allowlists and staging's Cloudflare rule lets in. |
| DNS for clients | The hub VPC's resolver | Names resolve the same way inside and outside the VPN. |
| Subnet associations | One (`use1-az1`) | The association is what costs money; the trade-off is that the VPN depends on that zone. |
| Dev and prod | Each peered to the hub, not to each other | Peering doesn't pass traffic on, so a VPN user reaches both but dev can't reach prod. |

**The private keys are in the Terraform state** (encrypted, readable only by the SSO admin role). A real setup would use AWS Private CA or keep the CA key offline.

## Connect

```sh
scripts/vpn-client-config.sh <user>     # writes ~/.bagel-vpn/<user>.ovpn
```

Import the file into the [AWS VPN Client](https://aws.amazon.com/vpn/client-vpn-download/) (or any OpenVPN client) and connect. The file contains that person's private key: give it only to them, never commit it.

## Remove someone's access

Remove them from `vpn_users` and apply: their certificate is destroyed, but a copy they kept would still be valid until it expires. To cut it off at once, upload a certificate revocation list that names it:

```sh
aws ec2 import-client-vpn-client-certificate-revocation-list --client-vpn-endpoint-id <id> --certificate-revocation-list file://crl.pem
```

## Cost

The subnet association is $0.10 an hour (about $2.40 a day), plus $0.05 per connected hour per person. The NAT gateway adds about $1.20 a day, plus $0.045 per GB.
