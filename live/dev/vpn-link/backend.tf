terraform {
  backend "s3" {
    key = "dev/vpn-link/terraform.tfstate"
  }
}
