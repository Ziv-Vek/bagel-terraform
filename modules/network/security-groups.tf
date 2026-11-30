data "http" "cloudflare_ips" {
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
  cloudflare_ipv4 = sort(jsondecode(data.http.cloudflare_ips.response_body).result.ipv4_cidrs)
}

resource "aws_ec2_managed_prefix_list" "cloudflare" {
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

# The site is proxied by Cloudflare, so the public ALB takes traffic only from Cloudflare's ranges.
# The Ingresses attach this group by its Name tag.
resource "aws_security_group" "public_alb" {
  name        = "${var.name}-alb-public"
  description = "Public ALB: HTTP and HTTPS from Cloudflare only"
  vpc_id      = module.vpc.vpc_id

  tags = { Name = "${var.name}-alb-public" }
}

resource "aws_vpc_security_group_ingress_rule" "public_alb_from_cloudflare" {
  for_each = toset(["80", "443"])

  security_group_id = aws_security_group.public_alb.id
  description       = "From Cloudflare"
  prefix_list_id    = aws_ec2_managed_prefix_list.cloudflare.id
  ip_protocol       = "tcp"
  from_port         = tonumber(each.value)
  to_port           = tonumber(each.value)
}

resource "aws_vpc_security_group_egress_rule" "public_alb_to_pods" {
  security_group_id = aws_security_group.public_alb.id
  description       = "To the pods, which listen on 8080"
  cidr_ipv4         = module.vpc.vpc_cidr_block
  ip_protocol       = "tcp"
  from_port         = 8080
  to_port           = 8080
}
