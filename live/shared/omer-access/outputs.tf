output "access_portal_url" {
  description = "Where to sign in, unless the Identity Center instance has a custom alias."
  value       = "https://${local.identity_store_id}.awsapps.com/start"
}

output "user_name" {
  description = "The Identity Center user name."
  value       = aws_identitystore_user.this.user_name
}

output "permission_set" {
  description = "The permission set the person signs in with."
  value       = aws_ssoadmin_permission_set.this.name
}

output "role_arn" {
  description = "The IAM role behind the permission set, as the clusters' access entries know it."
  value       = one(data.aws_iam_roles.this.arns)
}
