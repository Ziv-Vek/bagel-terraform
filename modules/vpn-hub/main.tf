# The shared "hub" VPC holds only the Client VPN endpoint and the NAT gateway VPN users leave through.
# Each environment's VPC is peered to it separately (modules/vpn-spoke); dev and prod aren't peered to
# each other, and peering doesn't pass traffic on, so a VPN user can reach both but dev can't reach prod.

resource "aws_vpc" "hub" {
  cidr_block           = var.cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = { Name = var.name }
}

resource "aws_default_security_group" "hub" {
  vpc_id = aws_vpc.hub.id
}

resource "aws_subnet" "endpoint" {
  vpc_id               = aws_vpc.hub.id
  cidr_block           = cidrsubnet(var.cidr, 8, 0)
  availability_zone_id = var.zone_id

  tags = { Name = "${var.name}-endpoint" }
}

resource "aws_subnet" "public" {
  vpc_id               = aws_vpc.hub.id
  cidr_block           = cidrsubnet(var.cidr, 8, 128)
  availability_zone_id = var.zone_id

  tags = { Name = "${var.name}-public" }
}

resource "aws_internet_gateway" "hub" {
  vpc_id = aws_vpc.hub.id

  tags = { Name = var.name }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.hub.id

  tags = { Name = "${var.name}-public" }
}

resource "aws_route" "public_internet" {
  route_table_id         = aws_route_table.public.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.hub.id
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

# VPN users' internet traffic leaves through this one address, which is what dev and staging allowlist.
resource "aws_eip" "nat" {
  domain = "vpc"

  tags = { Name = "${var.name}-nat" }
}

resource "aws_nat_gateway" "hub" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.public.id

  tags = { Name = var.name }

  depends_on = [aws_internet_gateway.hub]
}

# The endpoint subnet's routes. Each spoke adds a route to its VPC through its peering connection.
resource "aws_route_table" "endpoint" {
  vpc_id = aws_vpc.hub.id

  tags = { Name = "${var.name}-endpoint" }
}

resource "aws_route" "endpoint_internet" {
  route_table_id         = aws_route_table.endpoint.id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.hub.id
}

resource "aws_route_table_association" "endpoint" {
  subnet_id      = aws_subnet.endpoint.id
  route_table_id = aws_route_table.endpoint.id
}

resource "aws_security_group" "endpoint" {
  name        = "${var.name}-endpoint"
  description = "Client VPN endpoint: what VPN users reach is decided by the security groups they connect to"
  vpc_id      = aws_vpc.hub.id

  tags = { Name = "${var.name}-endpoint" }
}

resource "aws_vpc_security_group_egress_rule" "endpoint_all" {
  security_group_id = aws_security_group.endpoint.id
  description       = "Traffic from VPN users, to the peered VPCs and the internet"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

resource "aws_ec2_client_vpn_endpoint" "this" {
  description            = var.name
  server_certificate_arn = aws_acm_certificate.server.arn
  client_cidr_block      = var.client_cidr
  vpc_id                 = aws_vpc.hub.id
  security_group_ids     = [aws_security_group.endpoint.id]
  dns_servers            = [cidrhost(var.cidr, 2)]
  session_timeout_hours  = 8
  transport_protocol     = "udp"

  # Full tunnel: everything goes through the hub, so a VPN user always comes from the NAT's address.
  split_tunnel = false

  # Mutual TLS: the client certificates are signed by the same CA as the server certificate.
  authentication_options {
    type                       = "certificate-authentication"
    root_certificate_chain_arn = aws_acm_certificate.server.arn
  }

  connection_log_options {
    enabled = false
  }

  tags = { Name = var.name }
}

resource "aws_ec2_client_vpn_network_association" "endpoint" {
  client_vpn_endpoint_id = aws_ec2_client_vpn_endpoint.this.id
  subnet_id              = aws_subnet.endpoint.id
}

resource "aws_ec2_client_vpn_route" "internet" {
  client_vpn_endpoint_id = aws_ec2_client_vpn_endpoint.this.id
  destination_cidr_block = "0.0.0.0/0"
  target_vpc_subnet_id   = aws_ec2_client_vpn_network_association.endpoint.subnet_id
  description            = "The internet, through the NAT gateway of the hub"
}

resource "aws_ec2_client_vpn_authorization_rule" "internet" {
  client_vpn_endpoint_id = aws_ec2_client_vpn_endpoint.this.id
  target_network_cidr    = "0.0.0.0/0"
  authorize_all_groups   = true
  description            = "The internet, through the NAT gateway of the hub"
}
