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

variable "ecr_repositories" {
  description = "Image repositories to create, one per app component. Each becomes bagel/<name>."
  type        = set(string)
  default     = ["web", "api"]
}
