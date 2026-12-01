terraform {
  backend "s3" {
    key = "shared/vpn/terraform.tfstate"
  }
}
