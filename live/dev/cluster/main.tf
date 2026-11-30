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

  # Dev runs on Spot: cheaper, and an interruption only costs dev a pod restart.
  node_instance_types = ["t3.medium", "t3a.medium"]
  node_capacity_type  = "SPOT"
  node_count          = 3
}
