data "cloudflare_zone" "main" {
  filter = {
    name = var.domain
  }
}

resource "aws_acm_certificate" "site" {
  domain_name               = var.domain
  subject_alternative_names = ["*.${var.domain}"]
  validation_method         = "DNS"

  lifecycle {
    create_before_destroy = true
  }
}

locals {
  acm_validation = one([
    for option in aws_acm_certificate.site.domain_validation_options : option
    if option.domain_name == var.domain
  ])
}

resource "cloudflare_dns_record" "acm_validation" {
  zone_id = data.cloudflare_zone.main.id
  name    = trimsuffix(local.acm_validation.resource_record_name, ".")
  type    = local.acm_validation.resource_record_type
  content = trimsuffix(local.acm_validation.resource_record_value, ".")
  ttl     = 1
  proxied = false
  comment = "ACM validation for the ${var.domain} certificate (bagel-terraform, live/global)"
}

resource "aws_acm_certificate_validation" "site" {
  certificate_arn         = aws_acm_certificate.site.arn
  validation_record_fqdns = [trimsuffix(local.acm_validation.resource_record_name, ".")]

  depends_on = [cloudflare_dns_record.acm_validation]
}
