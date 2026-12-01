# Visitors reach Cloudflare, which connects to the ALB over HTTPS and checks the ACM certificate.
resource "cloudflare_zone_setting" "ssl" {
  zone_id    = data.cloudflare_zone.main.id
  setting_id = "ssl"
  value      = "strict"
}

resource "cloudflare_zone_setting" "always_use_https" {
  zone_id    = data.cloudflare_zone.main.id
  setting_id = "always_use_https"
  value      = "on"
}

resource "cloudflare_zone_setting" "min_tls_version" {
  zone_id    = data.cloudflare_zone.main.id
  setting_id = "min_tls_version"
  value      = "1.2"
}

# These names never change. Each points at an origin name, which external-dns keeps pointing at the
# current ALB. Production and staging go through Cloudflare, so staging is served the way production
# is. dev doesn't: its ALB accepts only allowlisted addresses, and through Cloudflare every visitor
# would arrive from Cloudflare's addresses instead of their own.
locals {
  hostnames = {
    (var.domain)            = { origin = "origin-prod.${var.domain}", proxied = true }
    "www.${var.domain}"     = { origin = "origin-prod.${var.domain}", proxied = true }
    "dev.${var.domain}"     = { origin = "origin-dev.${var.domain}", proxied = false }
    "staging.${var.domain}" = { origin = "origin-staging.${var.domain}", proxied = true }
  }
}

resource "cloudflare_dns_record" "public" {
  for_each = local.hostnames

  zone_id = data.cloudflare_zone.main.id
  name    = each.key
  type    = "CNAME"
  content = each.value.origin
  ttl     = 1
  proxied = each.value.proxied
  comment = "Owned by bagel-terraform (live/global). The origin name it points at belongs to external-dns."
}

# Production and staging go through Cloudflare. Pictures, CSS and JavaScript are cached by default; on
# top of that, their HTML is cached for a minute and the API is never cached.
resource "cloudflare_ruleset" "cache" {
  zone_id = data.cloudflare_zone.main.id
  name    = "bagel cache rules"
  kind    = "zone"
  phase   = "http_request_cache_settings"

  rules = [
    {
      description = "Never cache the API"
      expression  = "(http.request.uri.path eq \"/api\") or starts_with(http.request.uri.path, \"/api/\")"
      action      = "set_cache_settings"
      action_parameters = {
        cache = false
      }
    },
    {
      description = "Cache production and staging HTML for a minute"
      expression  = "(http.host in {\"${var.domain}\" \"www.${var.domain}\" \"staging.${var.domain}\"}) and (http.request.uri.path eq \"/\" or ends_with(http.request.uri.path, \".html\"))"
      action      = "set_cache_settings"
      action_parameters = {
        cache = true
        edge_ttl = {
          mode    = "override_origin"
          default = 60
        }
        browser_ttl = {
          mode = "respect_origin"
        }
      }
    },
  ]
}
