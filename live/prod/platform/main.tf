data "terraform_remote_state" "cluster" {
  backend = "s3"
  config = {
    bucket = "bagel-terraform-state-${var.aws_account_id}"
    key    = "prod/cluster/terraform.tfstate"
    region = var.region
  }
}

module "addon_iam" {
  source = "../../../modules/addon-iam"

  cluster_name = local.cluster.cluster_name

  # The prod cluster hosts only production.
  secret_readers = {
    production   = "production/"
    external-dns = "${local.cluster.cluster_name}/external-dns/"
  }
}

module "app_secrets" {
  source = "../../../modules/app-secrets"

  cluster_name = local.cluster.cluster_name
  environments = ["production"]
}

module "argocd" {
  source = "../../../modules/argocd-bootstrap"

  cluster_name  = local.cluster.cluster_name
  chart_version = "10.20.2"
  github_owner  = "Ziv-Vek"
  repositories  = ["bagel-argo-configs", "bagel-helm-charts"]

  # On the prod cluster, only the release manager can sync production, and Omer, who reviews the
  # project. Everyone else reads only.
  local_accounts  = ["developer", "release-manager", "omer"]
  rbac_policy_csv = <<-EOT
    p, role:release-manager, applications, sync, default/bagel-production, allow
    g, release-manager, role:release-manager
    g, omer, role:release-manager
  EOT

  # The UI goes on an internal ALB that only VPN users reach. Its security group comes from prod/vpn-link.
  ui = {
    hostname            = "argocd-prod.bagelangle.com"
    load_balancer_name  = "argocd-prod-internal"
    security_group_name = "bagel-prod-alb-internal"
  }

  depends_on = [module.addon_iam]
}
