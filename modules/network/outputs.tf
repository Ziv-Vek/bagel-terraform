output "vpc_id" {
  description = "The VPC's ID."
  value       = module.vpc.vpc_id
}

output "vpc_cidr" {
  description = "The VPC's IPv4 range."
  value       = module.vpc.vpc_cidr_block
}

output "private_subnet_ids" {
  description = "Private subnets, one per zone: nodes, pods and internal load balancers."
  value       = module.vpc.private_subnets
}

output "public_subnet_ids" {
  description = "Public subnets, one per zone: the public ALB and the NAT gateway."
  value       = module.vpc.public_subnets
}

output "public_subnet_cidrs" {
  description = "Public subnet ranges. The pods' network policies allow the ALB from these on 8080."
  value       = module.vpc.public_subnets_cidr_blocks
}

output "nat_public_ip" {
  description = "The NAT gateway's public IP: the source address of all outbound traffic from the private subnets."
  value       = module.vpc.nat_public_ips[0]
}

output "public_alb_security_group_id" {
  description = "The ALB security group open only to Cloudflare, if created."
  value       = try(aws_security_group.public_alb[0].id, null)
}

output "public_alb_security_group_name" {
  description = "Its Name tag, which the Ingress annotations use."
  value       = try(aws_security_group.public_alb[0].tags["Name"], null)
}

output "allowlist_alb_security_group_id" {
  description = "The ALB security group open only to alb_allowed_cidrs, if created."
  value       = try(aws_security_group.allowlist_alb[0].id, null)
}

output "allowlist_alb_security_group_name" {
  description = "Its Name tag, which the Ingress annotations use."
  value       = try(aws_security_group.allowlist_alb[0].tags["Name"], null)
}

output "route_table_ids" {
  description = "Every route table in the VPC (private and public), for routes to peered VPCs."
  value       = concat(module.vpc.private_route_table_ids, module.vpc.public_route_table_ids)
}
