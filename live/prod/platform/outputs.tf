output "secrets_reader_role_arns" {
  description = "Reader roles by key, for the SecretStores in bagel-argo-configs."
  value       = module.addon_iam.secrets_reader_role_arns
}

output "aws_load_balancer_controller_role_arn" {
  description = "The Load Balancer Controller's role."
  value       = module.addon_iam.aws_load_balancer_controller_role_arn
}

output "external_secrets_role_arn" {
  description = "External Secrets' own role."
  value       = module.addon_iam.external_secrets_role_arn
}

output "demo_secret_names" {
  description = "The demo secrets, by environment."
  value       = module.app_secrets.demo_secret_names
}

output "external_dns_token_secret_name" {
  description = "Where external-dns's Cloudflare token goes."
  value       = module.app_secrets.external_dns_token_secret_name
}

output "argocd_chart_version" {
  description = "The installed argo-cd chart version."
  value       = module.argocd.chart_version
}
