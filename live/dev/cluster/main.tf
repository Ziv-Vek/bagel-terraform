data "terraform_remote_state" "network" {
  backend = "s3"
  config = {
    bucket = "bagel-terraform-state-${var.aws_account_id}"
    key    = "dev/network/terraform.tfstate"
    region = var.region
  }
}

module "cluster" {
  source = "../../../modules/eks-cluster"

  name               = "bagel-dev"
  kubernetes_version = "1.37"

  vpc_id      = data.terraform_remote_state.network.outputs.vpc_id
  subnet_ids  = data.terraform_remote_state.network.outputs.private_subnet_ids
  admin_cidrs = var.admin_cidrs

  # Dev and staging carry no real traffic: two on-demand nodes, one per zone, are enough.
  node_instance_types = ["t3.medium"]
  node_capacity_type  = "ON_DEMAND"
  node_count          = 2
}
