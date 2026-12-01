# Mutual TLS with our own CA. Terraform generates the keys, so they're in the (encrypted) state; a real
# setup would use AWS Private CA or keep the CA key offline. Client VPN needs RSA 2048-bit keys.

resource "tls_private_key" "ca" {
  algorithm = "RSA"
  rsa_bits  = 2048
}

resource "tls_self_signed_cert" "ca" {
  private_key_pem       = tls_private_key.ca.private_key_pem
  is_ca_certificate     = true
  validity_period_hours = var.certificate_validity_hours

  subject {
    common_name  = "${var.name} VPN CA"
    organization = var.organization
  }

  allowed_uses = ["cert_signing", "crl_signing", "digital_signature"]
}

resource "tls_private_key" "server" {
  algorithm = "RSA"
  rsa_bits  = 2048
}

resource "tls_cert_request" "server" {
  private_key_pem = tls_private_key.server.private_key_pem
  dns_names       = [var.server_name]

  subject {
    common_name  = var.server_name
    organization = var.organization
  }
}

resource "tls_locally_signed_cert" "server" {
  cert_request_pem      = tls_cert_request.server.cert_request_pem
  ca_private_key_pem    = tls_private_key.ca.private_key_pem
  ca_cert_pem           = tls_self_signed_cert.ca.cert_pem
  validity_period_hours = var.certificate_validity_hours

  allowed_uses = ["digital_signature", "key_encipherment", "server_auth"]
}

resource "aws_acm_certificate" "server" {
  private_key       = tls_private_key.server.private_key_pem
  certificate_body  = tls_locally_signed_cert.server.cert_pem
  certificate_chain = tls_self_signed_cert.ca.cert_pem

  tags = { Name = "${var.name}-server" }

  lifecycle {
    create_before_destroy = true
  }
}

# One certificate per person, so one person's access can be revoked without touching anyone else's.
resource "tls_private_key" "client" {
  for_each = toset(var.users)

  algorithm = "RSA"
  rsa_bits  = 2048
}

resource "tls_cert_request" "client" {
  for_each = toset(var.users)

  private_key_pem = tls_private_key.client[each.key].private_key_pem

  subject {
    common_name  = "${each.key}.${var.server_name}"
    organization = var.organization
  }
}

resource "tls_locally_signed_cert" "client" {
  for_each = toset(var.users)

  cert_request_pem      = tls_cert_request.client[each.key].cert_request_pem
  ca_private_key_pem    = tls_private_key.ca.private_key_pem
  ca_cert_pem           = tls_self_signed_cert.ca.cert_pem
  validity_period_hours = var.certificate_validity_hours

  allowed_uses = ["digital_signature", "key_encipherment", "client_auth"]
}
