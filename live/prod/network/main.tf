module "network" {
  source = "../../../modules/network"

  name     = "bagel-prod"
  cidr     = "10.20.0.0/16"
  zone_ids = ["use1-az1", "use1-az2"]
}
