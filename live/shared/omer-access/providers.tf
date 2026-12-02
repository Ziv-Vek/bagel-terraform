provider "aws" {
  region              = var.region
  allowed_account_ids = [var.aws_account_id]

  default_tags {
    tags = {
      Project    = "bagel"
      ManagedBy  = "terraform"
      Repository = "bagel-terraform"
      Layer      = "shared/omer-access"
    }
  }
}
