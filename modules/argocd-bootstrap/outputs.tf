output "namespace" {
  description = "The namespace ArgoCD runs in."
  value       = helm_release.argocd.namespace
}

output "chart_version" {
  description = "The installed argo-cd chart version."
  value       = helm_release.argocd.version
}
