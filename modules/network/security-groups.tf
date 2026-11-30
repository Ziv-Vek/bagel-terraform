# Two ways into the internet-facing ALB, each optional:
# - from Cloudflare only (production: the site is proxied by Cloudflare);
# - from an allowlist of addresses only (dev and staging: only the team, never the public).
# The Ingresses attach a group by its Name tag.

locals {
  alb_ports = toset(["80", "443"])
}

data "http" "cloudflare_ips" {
  count = var.alb_cloudflare_access ? 1 : 0

  url             = "https://api.cloudflare.com/client/v4/ips"
  request_headers = { Accept = "application/json" }

  lifecycle {
    postcondition {
      condition     = self.status_code == 200 && jsondecode(self.response_body).success
      error_message = "Couldn't read Cloudflare's IP ranges from api.cloudflare.com."
    }
  }
}

locals {
  cloudflare_ipv4 = var.alb_cloudflare_access ? sort(jsondecode(data.http.cloudflare_ips[0].response_body).result.ipv4_cidrs) : []
}

resource "aws_ec2_managed_prefix_list" "cloudflare" {
  count = var.alb_cloudflare_access ? 1 : 0

  name           = "${var.name}-cloudflare-ipv4"
  address_family = "IPv4"
  max_entries    = length(local.cloudflare_ipv4)

  dynamic "entry" {
    for_each = local.cloudflare_ipv4
    content {
      cidr        = entry.value
      description = "Cloudflare"
    }
  }

  tags = { Name = "${var.name}-cloudflare-ipv4" }
}

resource "aws_security_group" "public_alb" {
  count = var.alb_cloudflare_access ? 1 : 0

  name        = "${var.name}-alb-public"
  description = "Public ALB: HTTP and HTTPS from Cloudflare only"
  vpc_id      = module.vpc.vpc_id

  tags = { Name = "${var.name}-alb-public" }
}

resource "aws_vpc_security_group_ingress_rule" "public_alb_from_cloudflare" {
  for_each = var.alb_cloudflare_access ? local.alb_ports : toset([])

  security_group_id = aws_security_group.public_alb[0].id
  description       = "From Cloudflare"
  prefix_list_id    = aws_ec2_managed_prefix_list.cloudflare[0].id
  ip_protocol       = "tcp"
  from_port         = tonumber(each.value)
  to_port           = tonumber(each.value)
}

resource "aws_vpc_security_group_egress_rule" "public_alb_to_pods" {
  count = var.alb_cloudflare_access ? 1 : 0

  security_group_id = aws_security_group.public_alb[0].id
  description       = "To the pods, which listen on 8080"
  cidr_ipv4         = module.vpc.vpc_cidr_block
  ip_protocol       = "tcp"
  from_port         = 8080
  to_port           = 8080
}

resource "aws_security_group" "allowlist_alb" {
  count = length(var.alb_allowed_cidrs) > 0 ? 1 : 0

  name        = "${var.name}-alb-allowlist"
  description = "ALB: HTTP and HTTPS from allowlisted addresses only"
  vpc_id      = module.vpc.vpc_id

  tags = { Name = "${var.name}-alb-allowlist" }
}

resource "aws_vpc_security_group_ingress_rule" "allowlist_alb" {
  for_each = { for pair in setproduct(var.alb_allowed_cidrs, local.alb_ports) : "${pair[0]}:${pair[1]}" => pair }

  security_group_id = aws_security_group.allowlist_alb[0].id
  description       = "From an allowlisted address"
  cidr_ipv4         = each.value[0]
  ip_protocol       = "tcp"
  from_port         = tonumber(each.value[1])
  to_port           = tonumber(each.value[1])
}

resource "aws_vpc_security_group_egress_rule" "allowlist_alb_to_pods" {
  count = length(var.alb_allowed_cidrs) > 0 ? 1 : 0

  security_group_id = aws_security_group.allowlist_alb[0].id
  description       = "To the pods, which listen on 8080"
  cidr_ipv4         = module.vpc.vpc_cidr_block
  ip_protocol       = "tcp"
  from_port         = 8080
  to_port           = 8080
}

moved {
  from = aws_ec2_managed_prefix_list.cloudflare
  to   = aws_ec2_managed_prefix_list.cloudflare[0]
}

moved {
  from = aws_security_group.public_alb
  to   = aws_security_group.public_alb[0]
}

moved {
  from = aws_vpc_security_group_egress_rule.public_alb_to_pods
  to   = aws_vpc_security_group_egress_rule.public_alb_to_pods[0]
}
