terraform {
  backend "s3" {
    key = "prod/vpn-link/terraform.tfstate"
  }
}
