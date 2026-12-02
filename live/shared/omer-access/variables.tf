variable "aws_account_id" {
  description = "The only AWS account this configuration may change. Terraform stops if the credentials belong to another account."
  type        = string

  validation {
    condition     = can(regex("^[0-9]{12}$", var.aws_account_id))
    error_message = "aws_account_id must be a 12-digit AWS account ID."
  }
}

variable "region" {
  description = "The region of the clusters."
  type        = string
  default     = "us-east-1"
}

variable "person" {
  description = "Who gets the access: their IAM Identity Center user name and their name. Kept in terraform.tfvars."
  type = object({
    user_name  = string
    first_name = string
    last_name  = string
  })

  validation {
    condition     = can(regex("^[a-z][a-z0-9.-]*$", var.person.user_name))
    error_message = "person.user_name may hold lowercase letters, digits, dots and hyphens."
  }
}

variable "clusters" {
  description = "The EKS clusters the person can read."
  type        = list(string)
  default     = ["bagel-dev", "bagel-prod"]
}
