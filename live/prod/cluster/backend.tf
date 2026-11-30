terraform {
  backend "s3" {
    key = "prod/cluster/terraform.tfstate"
  }
}
