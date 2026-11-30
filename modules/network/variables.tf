variable "name" {
  description = "Name of the VPC and the prefix of everything in it, e.g. bagel-dev. The Load Balancer Controller finds the VPC by this Name tag."
  type        = string
}

variable "cidr" {
  description = "The VPC's IPv4 range, a /16. It mustn't overlap the other VPCs or the VPN client range, because the VPCs are peered to the VPN later."
  type        = string

  validation {
    condition     = can(cidrhost(var.cidr, 0)) && split("/", var.cidr)[1] == "16"
    error_message = "cidr must be an IPv4 /16, e.g. 10.10.0.0/16."
  }
}

variable "zone_ids" {
  description = "Availability zone IDs, not names: a name like us-east-1a maps to a different zone in each account. EKS needs at least two and doesn't support use1-az3."
  type        = list(string)

  validation {
    condition     = length(var.zone_ids) >= 2 && !contains(var.zone_ids, "use1-az3")
    error_message = "zone_ids needs at least two zones, and not use1-az3."
  }
}
