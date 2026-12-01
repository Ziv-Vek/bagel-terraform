variable "aws_account_id" {
  description = "The only AWS account this configuration may change. Terraform stops if the credentials belong to another account."
  type        = string

  validation {
    condition     = can(regex("^[0-9]{12}$", var.aws_account_id))
    error_message = "aws_account_id must be a 12-digit AWS account ID."
  }
}

variable "region" {
  description = "The AWS region of the dev environment."
  type        = string
  default     = "us-east-1"
}

variable "alb_allowed_cidrs" {
  description = "Addresses allowed to reach dev and staging, e.g. [\"203.0.113.7/32\"]: the team's IPs (dev/vpn-link adds the VPN's exit address). Kept in terraform.tfvars, out of Git."
  type        = list(string)
}
