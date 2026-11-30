module "network" {
  source = "../../../modules/network"

  name     = "bagel-dev"
  cidr     = "10.10.0.0/16"
  zone_ids = ["use1-az1", "use1-az2"]
}
