module "vpn_hub" {
  source = "../../../modules/vpn-hub"

  name         = "bagel-vpn"
  cidr         = "10.30.0.0/16"
  client_cidr  = "10.100.0.0/22"
  zone_id      = "use1-az1"
  server_name  = "vpn.bagelangle.com"
  organization = "Bagel Angle"
  users        = var.vpn_users
}
