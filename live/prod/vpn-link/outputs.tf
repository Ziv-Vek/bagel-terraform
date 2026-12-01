output "internal_alb_security_group_name" {
  description = "The internal ALB's security group, for ArgoCD's Ingress."
  value       = module.vpn_link.internal_alb_security_group_name
}
