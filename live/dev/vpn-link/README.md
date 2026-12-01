# dev/vpn-link

Links the dev VPC to the VPN hub ([`shared/vpn`](../../shared/vpn/)), built by [`modules/vpn-spoke`](../../../modules/vpn-spoke/). State: `dev/vpn-link/terraform.tfstate`. Apply it after `shared/vpn`; destroying it removes only this environment's link, and the VPN keeps working for the others.

| Creates | Why |
|---|---|
| A peering connection to the hub, and routes both ways | VPN traffic reaches this VPC, and replies go back |
| A Client VPN route and authorization rule for this VPC's range | The endpoint sends this range through the hub and lets users reach it |
| `bagel-dev-alb-internal`: HTTP and HTTPS only from the VPN endpoint's security group | ArgoCD's UI sits on an internal ALB that only VPN users reach |
| The hub's NAT address on `bagel-dev-alb-allowlist` (80, 443) | So VPN users can reach dev and staging (D55) |
