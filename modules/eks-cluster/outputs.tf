output "cluster_name" {
  description = "The cluster's name."
  value       = module.eks.cluster_name
}

output "cluster_endpoint" {
  description = "The API server's URL."
  value       = module.eks.cluster_endpoint
}

output "cluster_certificate_authority_data" {
  description = "The cluster CA, base64-encoded, for kubeconfigs and the Kubernetes and Helm providers."
  value       = module.eks.cluster_certificate_authority_data
}

output "cluster_security_group_id" {
  description = "The security group EKS attaches to the control plane and, by default, to pods."
  value       = module.eks.cluster_security_group_id
}

output "node_security_group_id" {
  description = "The nodes' security group."
  value       = module.eks.node_security_group_id
}
