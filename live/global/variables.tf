variable "aws_account_id" {
  description = "The only AWS account this configuration may change. Terraform stops if the credentials belong to another account."
  type        = string

  validation {
    condition     = can(regex("^[0-9]{12}$", var.aws_account_id))
    error_message = "aws_account_id must be a 12-digit AWS account ID."
  }
}

variable "region" {
  description = "The AWS region for the shared resources."
  type        = string
  default     = "us-east-1"
}

variable "domain" {
  description = "The public domain. Its DNS zone is on Cloudflare; the certificate covers it and its subdomains."
  type        = string
  default     = "bagelangle.com"
}

variable "github_subject_prefix" {
  description = "The bagel repo's OIDC subject prefix, as GitHub reports it (GET /repos/Ziv-Vek/bagel/actions/oidc/customization/sub). It contains the owner and repo IDs, so another repo that later takes the same name can't assume the CI role."
  type        = string
  default     = "repo:Ziv-Vek@95161526/bagel@1475464803"

  validation {
    condition     = can(regex("^repo:[^:*?]+$", var.github_subject_prefix))
    error_message = "github_subject_prefix must look like repo:OWNER@ID/REPO@ID, with no wildcards."
  }
}

variable "ecr_repositories" {
  description = "Image repositories to create, one per app component. Each becomes bagel/<name>."
  type        = set(string)
  default     = ["web", "api"]
}
