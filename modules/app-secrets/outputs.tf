output "demo_secret_names" {
  description = "The demo secrets, by environment."
  value       = { for env, secret in aws_secretsmanager_secret.demo : env => secret.name }
}

output "external_dns_token_secret_name" {
  description = "The entry that holds external-dns's Cloudflare token."
  value       = aws_secretsmanager_secret.external_dns_cloudflare_token.name
}
