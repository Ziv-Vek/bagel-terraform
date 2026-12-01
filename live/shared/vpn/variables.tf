variable "aws_account_id" {
  description = "The only AWS account this configuration may change. Terraform stops if the credentials belong to another account."
  type        = string

  validation {
    condition     = can(regex("^[0-9]{12}$", var.aws_account_id))
    error_message = "aws_account_id must be a 12-digit AWS account ID."
  }
}

variable "region" {
  description = "The AWS region of the VPN hub."
  type        = string
  default     = "us-east-1"
}

variable "vpn_users" {
  description = "People who get a VPN client certificate, one each, e.g. [\"alice\"]. Kept in terraform.tfvars."
  type        = list(string)
}
