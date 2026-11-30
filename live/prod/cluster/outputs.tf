output "cluster_name" {
  description = "The prod cluster's name."
  value       = module.cluster.cluster_name
}

output "cluster_endpoint" {
  description = "The API server's URL."
  value       = module.cluster.cluster_endpoint
}

output "cluster_certificate_authority_data" {
  description = "The cluster CA, base64-encoded."
  value       = module.cluster.cluster_certificate_authority_data
}

output "cluster_security_group_id" {
  description = "The cluster security group (control plane and pods)."
  value       = module.cluster.cluster_security_group_id
}

output "node_security_group_id" {
  description = "The nodes' security group."
  value       = module.cluster.node_security_group_id
}
