output "aws_load_balancer_controller_role_arn" {
  description = "The Load Balancer Controller's role (Pod Identity, kube-system/aws-load-balancer-controller)."
  value       = module.aws_load_balancer_controller.iam_role_arn
}

output "external_secrets_role_arn" {
  description = "External Secrets' own role (Pod Identity, external-secrets/external-secrets). It can only assume the reader roles."
  value       = module.external_secrets.iam_role_arn
}

output "secrets_reader_role_arns" {
  description = "The reader roles, by key. The SecretStores in bagel-argo-configs name these."
  value       = { for key, role in aws_iam_role.secrets_reader : key => role.arn }
}
