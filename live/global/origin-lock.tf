# The proxied environments' ALBs (production, staging) accept only Cloudflare's addresses. That proves
# a request came from Cloudflare, not through *our* zone: anyone can point their own Cloudflare zone at
# our ALB and skip our rules. So Cloudflare adds a secret header to every request it proxies for this
# zone, and an AWS WAF on those ALBs blocks every request without it.

resource "random_password" "origin_secret" {
  length  = 48
  special = false
}

resource "cloudflare_ruleset" "origin_header" {
  zone_id = data.cloudflare_zone.main.id
  name    = "bagel origin header"
  kind    = "zone"
  phase   = "http_request_late_transform"

  rules = [
    {
      description = "Prove to the ALBs that the request came through this zone"
      expression  = "true"
      action      = "rewrite"
      action_parameters = {
        headers = {
          "X-Origin-Verify" = {
            operation = "set"
            value     = random_password.origin_secret.result
          }
        }
      }
    },
  ]
}

# Attached to the ALBs by the Load Balancer Controller (the Ingresses' wafv2-acl-arn annotation): the
# controller removes any web ACL that its Ingresses don't name.
resource "aws_wafv2_web_acl" "origin" {
  name        = "bagel-cloudflare-origin"
  description = "Allows only requests that came through the bagelangle.com Cloudflare zone"
  scope       = "REGIONAL"

  default_action {
    block {}
  }

  rule {
    name     = "came-through-our-zone"
    priority = 0

    action {
      allow {}
    }

    statement {
      byte_match_statement {
        search_string         = random_password.origin_secret.result
        positional_constraint = "EXACTLY"

        field_to_match {
          single_header {
            name = "x-origin-verify"
          }
        }

        text_transformation {
          priority = 0
          type     = "NONE"
        }
      }
    }

    # No sampled requests: they would show the header, secret included, in the console.
    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "bagel-origin-header-allowed"
      sampled_requests_enabled   = false
    }
  }

  visibility_config {
    cloudwatch_metrics_enabled = true
    metric_name                = "bagel-cloudflare-origin"
    sampled_requests_enabled   = false
  }
}

# staging is proxied like production, but only for the team: Cloudflare sees the visitor's real address.
resource "cloudflare_ruleset" "firewall" {
  zone_id = data.cloudflare_zone.main.id
  name    = "bagel firewall rules"
  kind    = "zone"
  phase   = "http_request_firewall_custom"

  rules = [
    {
      description = "staging is for the team only"
      expression  = "(http.host eq \"staging.${var.domain}\" and not ip.src in {${join(" ", var.team_cidrs)}})"
      action      = "block"
    },
  ]
}
