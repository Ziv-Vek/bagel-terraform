data "terraform_remote_state" "cluster" {
  backend = "s3"
  config = {
    bucket = "bagel-terraform-state-${var.aws_account_id}"
    key    = "dev/cluster/terraform.tfstate"
    region = var.region
  }
}

module "addon_iam" {
  source = "../../../modules/addon-iam"

  cluster_name = local.cluster.cluster_name

  # The dev cluster hosts dev and staging; each gets a reader for its own secrets only.
  secret_readers = {
    dev          = "dev/"
    staging      = "staging/"
    external-dns = "${local.cluster.cluster_name}/external-dns/"
  }
}

module "app_secrets" {
  source = "../../../modules/app-secrets"

  cluster_name = local.cluster.cluster_name
  environments = ["dev", "staging"]
}

module "argocd" {
  source = "../../../modules/argocd-bootstrap"

  cluster_name  = local.cluster.cluster_name
  chart_version = "10.20.2"
  github_owner  = "Ziv-Vek"
  repositories  = ["bagel-argo-configs", "bagel-helm-charts"]

  # On the dev cluster, developers can sync dev and staging, and so can Omer, who reviews the project.
  # Everyone else reads only.
  local_accounts  = ["developer", "omer"]
  rbac_policy_csv = <<-EOT
    p, role:developer, applications, sync, default/bagel-dev, allow
    p, role:developer, applications, sync, default/bagel-staging, allow
    g, developer, role:developer
    g, omer, role:developer
  EOT

  # The UI goes on an internal ALB that only VPN users reach. Its security group comes from dev/vpn-link.
  ui = {
    hostname            = "argocd-dev.bagelangle.com"
    load_balancer_name  = "argocd-dev-internal"
    security_group_name = "bagel-dev-alb-internal"
  }

  depends_on = [module.addon_iam]
}
