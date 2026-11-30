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

# The public names never change. Each points at its cluster's origin name, which external-dns keeps
# pointing at the cluster's current ALB.
locals {
  public_names = {
    "dev.${var.domain}"     = "origin-dev.${var.domain}"
    "staging.${var.domain}" = "origin-dev.${var.domain}"
  }
}

resource "cloudflare_dns_record" "public" {
  for_each = local.public_names

  zone_id = data.cloudflare_zone.main.id
  name    = each.key
  type    = "CNAME"
  content = each.value
  ttl     = 1
  proxied = true
  comment = "Public name (bagel-terraform, live/global). The origin name it points at belongs to external-dns."
}

# Pictures, CSS and JavaScript are cached by default. On top of that: production HTML is cached for a
# minute, and dev, staging and the API are never cached.
resource "cloudflare_ruleset" "cache" {
  zone_id = data.cloudflare_zone.main.id
  name    = "bagel cache rules"
  kind    = "zone"
  phase   = "http_request_cache_settings"

  rules = [
    {
      description = "Never cache dev, staging or the API"
      expression  = "(http.host in {\"dev.${var.domain}\" \"staging.${var.domain}\"}) or (http.request.uri.path eq \"/api\") or starts_with(http.request.uri.path, \"/api/\")"
      action      = "set_cache_settings"
      action_parameters = {
        cache = false
      }
    },
    {
      description = "Cache production HTML for a minute"
      expression  = "(http.host in {\"${var.domain}\" \"www.${var.domain}\"}) and (http.request.uri.path eq \"/\" or ends_with(http.request.uri.path, \".html\"))"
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
