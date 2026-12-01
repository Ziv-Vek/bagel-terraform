variable "name" {
  description = "The environment's name prefix, e.g. bagel-dev."
  type        = string
}

variable "vpc_id" {
  description = "The environment's VPC."
  type        = string
}

variable "vpc_cidr" {
  description = "The environment's VPC range."
  type        = string
}

variable "route_table_ids" {
  description = "Every route table in the environment's VPC; each gets a route to the hub."
  type        = list(string)
}

variable "hub" {
  description = "The VPN hub's outputs (live/shared/vpn)."
  type = object({
    vpc_id                     = string
    vpc_cidr                   = string
    endpoint_route_table_id    = string
    endpoint_subnet_id         = string
    client_vpn_endpoint_id     = string
    endpoint_security_group_id = string
    nat_public_ip              = string
  })
}

variable "allowlist_security_group_id" {
  description = "The environment's allowlist ALB security group, if it has one. VPN users' exit address is added to it."
  type        = string
  default     = null
}
