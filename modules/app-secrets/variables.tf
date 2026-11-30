variable "cluster_name" {
  description = "The cluster whose external-dns uses the Cloudflare token entry."
  type        = string
}

variable "environments" {
  description = "Environments on this cluster. Each gets <env>/bagel/demo-secret."
  type        = list(string)
}
