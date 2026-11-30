# The demo secrets are random and written with a write-only argument, so their values never reach
# the Terraform state. Rotating one for the demo is done outside Terraform, which never reverts it.
ephemeral "random_password" "demo" {
  for_each = toset(var.environments)

  length  = 32
  special = false
}

resource "aws_secretsmanager_secret" "demo" {
  for_each = toset(var.environments)

  name        = "${each.key}/bagel/demo-secret"
  description = "The ${each.key} demo secret behind the bagel API's /api/secret. It proves External Secrets delivers values; it protects nothing."

  # Deleted at once on destroy, so a rebuild can reuse the name.
  recovery_window_in_days = 0
}

resource "aws_secretsmanager_secret_version" "demo" {
  for_each = toset(var.environments)

  secret_id                = aws_secretsmanager_secret.demo[each.key].id
  secret_string_wo         = ephemeral.random_password.demo[each.key].result
  secret_string_wo_version = 1
}

# Only the container: the token is put in by a script that reads it locally, so it never passes
# through Terraform.
resource "aws_secretsmanager_secret" "external_dns_cloudflare_token" {
  name        = "${var.cluster_name}/external-dns/cloudflare-token"
  description = "Cloudflare API token for external-dns on ${var.cluster_name} (Zone Read and DNS Edit on one zone). The value is set outside Terraform."

  recovery_window_in_days = 0
}
