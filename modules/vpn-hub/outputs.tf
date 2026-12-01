output "vpc_id" {
  description = "The hub VPC."
  value       = aws_vpc.hub.id
}

output "vpc_cidr" {
  description = "The hub VPC's range."
  value       = aws_vpc.hub.cidr_block
}

output "endpoint_route_table_id" {
  description = "The endpoint subnet's route table; each spoke adds its route here."
  value       = aws_route_table.endpoint.id
}

output "endpoint_subnet_id" {
  description = "The subnet the endpoint is associated with; Client VPN routes target it."
  value       = aws_ec2_client_vpn_network_association.endpoint.subnet_id
}

output "client_vpn_endpoint_id" {
  description = "The Client VPN endpoint."
  value       = aws_ec2_client_vpn_endpoint.this.id
}

output "endpoint_security_group_id" {
  description = "The endpoint's security group. VPN traffic into a spoke comes from it, so spoke security groups allow it by this ID."
  value       = aws_security_group.endpoint.id
}

output "nat_public_ip" {
  description = "The address VPN users reach the internet from; dev and staging allowlist it."
  value       = aws_eip.nat.public_ip
}

output "ca_certificate_pem" {
  description = "The CA certificate, for client configurations."
  value       = tls_self_signed_cert.ca.cert_pem
}

output "client_certificates_pem" {
  description = "Each person's client certificate."
  value       = { for user, cert in tls_locally_signed_cert.client : user => cert.cert_pem }
}

output "client_private_keys_pem" {
  description = "Each person's client private key. Goes only into that person's VPN configuration file."
  value       = { for user, key in tls_private_key.client : user => key.private_key_pem }
  sensitive   = true
}
