output "internal_alb_security_group_name" {
  description = "The internal ALB's security group Name tag, for ArgoCD's Ingress annotations."
  value       = aws_security_group.internal_alb.tags["Name"]
}

output "peering_connection_id" {
  description = "The peering connection to the hub."
  value       = aws_vpc_peering_connection.hub.id
}
