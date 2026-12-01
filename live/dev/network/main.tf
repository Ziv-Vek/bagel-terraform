module "network" {
  source = "../../../modules/network"

  name     = "bagel-dev"
  cidr     = "10.10.0.0/16"
  zone_ids = ["use1-az1", "use1-az2"]

  # Two internet-facing ALBs in this VPC. dev's accepts only the allowlisted addresses (in
  # terraform.tfvars, out of Git). staging's goes through Cloudflare like production's, so it
  # accepts only Cloudflare; Cloudflare keeps staging to the team (live/global).
  alb_cloudflare_access = true
  alb_allowed_cidrs     = var.alb_allowed_cidrs
}
