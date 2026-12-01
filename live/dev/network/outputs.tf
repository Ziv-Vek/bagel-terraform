output "vpc_id" {
  description = "The dev VPC."
  value       = module.network.vpc_id
}

output "vpc_cidr" {
  description = "The dev VPC's IPv4 range."
  value       = module.network.vpc_cidr
}

output "private_subnet_ids" {
  description = "Private subnets, one per zone: nodes, pods and internal load balancers."
  value       = module.network.private_subnet_ids
}

output "public_subnet_ids" {
  description = "Public subnets, one per zone: the public ALB and the NAT gateway."
  value       = module.network.public_subnet_ids
}

output "public_subnet_cidrs" {
  description = "Public subnet ranges, for the pods' network policies."
  value       = module.network.public_subnet_cidrs
}

output "nat_public_ip" {
  description = "The source address of all outbound traffic from the private subnets."
  value       = module.network.nat_public_ip
}

output "allowlist_alb_security_group_name" {
  description = "The ALB security group for dev and staging: open only to the allowlisted addresses. The Ingress annotations name it."
  value       = module.network.allowlist_alb_security_group_name
}

output "route_table_ids" {
  description = "Every route table in the VPC, for the VPN link's routes."
  value       = module.network.route_table_ids
}

output "allowlist_alb_security_group_id" {
  description = "The same group's ID, for the VPN link's rule."
  value       = module.network.allowlist_alb_security_group_id
}

output "public_alb_security_group_name" {
  description = "The Cloudflare-only ALB security group, for staging's ALB. The Ingress annotations name it."
  value       = module.network.public_alb_security_group_name
}
