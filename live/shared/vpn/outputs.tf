output "hub" {
  description = "What each environment's vpn-link needs from the hub."
  value = {
    vpc_id                     = module.vpn_hub.vpc_id
    vpc_cidr                   = module.vpn_hub.vpc_cidr
    endpoint_route_table_id    = module.vpn_hub.endpoint_route_table_id
    endpoint_subnet_id         = module.vpn_hub.endpoint_subnet_id
    client_vpn_endpoint_id     = module.vpn_hub.client_vpn_endpoint_id
    endpoint_security_group_id = module.vpn_hub.endpoint_security_group_id
    nat_public_ip              = module.vpn_hub.nat_public_ip
  }
}

output "client_vpn_endpoint_id" {
  description = "The Client VPN endpoint, for exporting the client configuration."
  value       = module.vpn_hub.client_vpn_endpoint_id
}

output "ca_certificate_pem" {
  description = "The VPN CA certificate."
  value       = module.vpn_hub.ca_certificate_pem
}

output "client_certificates_pem" {
  description = "Each person's client certificate."
  value       = module.vpn_hub.client_certificates_pem
}

output "client_private_keys_pem" {
  description = "Each person's client private key (sensitive)."
  value       = module.vpn_hub.client_private_keys_pem
  sensitive   = true
}
