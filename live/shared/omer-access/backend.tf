terraform {
  backend "s3" {
    key = "shared/omer-access/terraform.tfstate"
  }
}
