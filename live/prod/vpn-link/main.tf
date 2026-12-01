data "terraform_remote_state" "network" {
  backend = "s3"
  config = {
    bucket = "bagel-terraform-state-${var.aws_account_id}"
    key    = "prod/network/terraform.tfstate"
    region = var.region
  }
}

data "terraform_remote_state" "vpn" {
  backend = "s3"
  config = {
    bucket = "bagel-terraform-state-${var.aws_account_id}"
    key    = "shared/vpn/terraform.tfstate"
    region = var.region
  }
}

module "vpn_link" {
  source = "../../../modules/vpn-spoke"

  name            = "bagel-prod"
  vpc_id          = data.terraform_remote_state.network.outputs.vpc_id
  vpc_cidr        = data.terraform_remote_state.network.outputs.vpc_cidr
  route_table_ids = data.terraform_remote_state.network.outputs.route_table_ids
  hub             = data.terraform_remote_state.vpn.outputs.hub
}
