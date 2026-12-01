variable "name" {
  description = "Name of the hub VPC and its VPN endpoint, e.g. bagel-vpn."
  type        = string
}

variable "cidr" {
  description = "The hub VPC's range. It mustn't overlap any spoke VPC or the client range."
  type        = string
}

variable "client_cidr" {
  description = "Addresses given to VPN clients (at least a /22). It mustn't overlap any VPC or the users' home networks."
  type        = string
}

variable "zone_id" {
  description = "The availability zone ID of the endpoint's one subnet. One association keeps the cost down; the trade-off is that the VPN depends on that zone."
  type        = string
}

variable "server_name" {
  description = "The name in the VPN server certificate, e.g. vpn.example.com. It doesn't have to resolve."
  type        = string
}

variable "organization" {
  description = "Organization name in the certificates."
  type        = string
}

variable "users" {
  description = "People who get a client certificate (one each)."
  type        = list(string)
}

variable "certificate_validity_hours" {
  description = "How long the CA, server and client certificates are valid."
  type        = number
  default     = 8760
}
