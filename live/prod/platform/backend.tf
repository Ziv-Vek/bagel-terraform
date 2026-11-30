terraform {
  backend "s3" {
    key = "prod/platform/terraform.tfstate"
  }
}
