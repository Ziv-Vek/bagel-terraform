# Links one environment's VPC to the VPN hub: peering, routes both ways, the VPN route and
# authorization for this VPC, and the security groups that let VPN users in.

resource "aws_vpc_peering_connection" "hub" {
  vpc_id      = var.vpc_id
  peer_vpc_id = var.hub.vpc_id
  auto_accept = true

  tags = { Name = "${var.name}-to-vpn-hub" }
}

resource "aws_route" "to_hub" {
  for_each = toset(var.route_table_ids)

  route_table_id            = each.value
  destination_cidr_block    = var.hub.vpc_cidr
  vpc_peering_connection_id = aws_vpc_peering_connection.hub.id
}

resource "aws_route" "from_hub" {
  route_table_id            = var.hub.endpoint_route_table_id
  destination_cidr_block    = var.vpc_cidr
  vpc_peering_connection_id = aws_vpc_peering_connection.hub.id
}

resource "aws_ec2_client_vpn_route" "this" {
  client_vpn_endpoint_id = var.hub.client_vpn_endpoint_id
  destination_cidr_block = var.vpc_cidr
  target_vpc_subnet_id   = var.hub.endpoint_subnet_id
  description            = "${var.name} VPC"

  depends_on = [aws_route.from_hub]
}

resource "aws_ec2_client_vpn_authorization_rule" "this" {
  client_vpn_endpoint_id = var.hub.client_vpn_endpoint_id
  target_network_cidr    = var.vpc_cidr
  authorize_all_groups   = true
  description            = "${var.name} VPC"
}

# The internal ALB (ArgoCD's UI) accepts only VPN users: traffic arriving from the endpoint's
# security group across the peering connection.
resource "aws_security_group" "internal_alb" {
  name        = "${var.name}-alb-internal"
  description = "Internal ALB: HTTP and HTTPS from VPN users only"
  vpc_id      = var.vpc_id

  tags = { Name = "${var.name}-alb-internal" }
}

resource "aws_vpc_security_group_ingress_rule" "internal_alb_from_vpn" {
  for_each = toset(["80", "443"])

  security_group_id            = aws_security_group.internal_alb.id
  description                  = "From VPN users"
  referenced_security_group_id = var.hub.endpoint_security_group_id
  ip_protocol                  = "tcp"
  from_port                    = tonumber(each.value)
  to_port                      = tonumber(each.value)

  depends_on = [aws_vpc_peering_connection.hub]
}

resource "aws_vpc_security_group_egress_rule" "internal_alb_to_pods" {
  security_group_id = aws_security_group.internal_alb.id
  description       = "To the pods, which listen on 8080"
  cidr_ipv4         = var.vpc_cidr
  ip_protocol       = "tcp"
  from_port         = 8080
  to_port           = 8080
}

# Environments that the public mustn't reach (dev and staging) allowlist the VPN's exit address on
# their internet-facing ALB, so "connected to the VPN" is enough to reach them.
resource "aws_vpc_security_group_ingress_rule" "allowlist_from_vpn" {
  for_each = var.allowlist_security_group_id == null ? toset([]) : toset(["80", "443"])

  security_group_id = var.allowlist_security_group_id
  description       = "From VPN users (the NAT address of the hub)"
  cidr_ipv4         = "${var.hub.nat_public_ip}/32"
  ip_protocol       = "tcp"
  from_port         = tonumber(each.value)
  to_port           = tonumber(each.value)
}
