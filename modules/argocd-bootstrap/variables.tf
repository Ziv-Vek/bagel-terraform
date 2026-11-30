variable "cluster_name" {
  description = "The cluster ArgoCD runs on. Names its deploy keys on GitHub."
  type        = string
}

variable "chart_version" {
  description = "argo-cd Helm chart version, pinned."
  type        = string
}

variable "github_owner" {
  description = "The GitHub account that owns the repositories."
  type        = string
}

variable "repositories" {
  description = "Repositories ArgoCD reads. Each gets its own read-only deploy key."
  type        = list(string)
}

variable "reconciliation_timeout" {
  description = "How often ArgoCD checks Git for changes."
  type        = string
  default     = "60s"
}

variable "local_accounts" {
  description = "Local ArgoCD accounts allowed to log in (besides admin). Their permissions come from rbac_policy_csv."
  type        = list(string)
  default     = []
}

variable "rbac_policy_csv" {
  description = "ArgoCD RBAC rules. Everyone else gets role:readonly."
  type        = string
}
