module "network" {
  source = "../../../modules/network"

  name     = "bagel-dev"
  cidr     = "10.10.0.0/16"
  zone_ids = ["use1-az1", "use1-az2"]

  # dev and staging are for the team only: their ALB accepts only the allowlisted addresses
  # (in terraform.tfvars, out of Git), never the public or Cloudflare.
  alb_cloudflare_access = false
  alb_allowed_cidrs     = var.alb_allowed_cidrs
}
