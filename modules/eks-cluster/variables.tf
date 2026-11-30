variable "name" {
  description = "Cluster name, e.g. bagel-dev."
  type        = string
}

variable "kubernetes_version" {
  description = "Kubernetes version, pinned. Upgrades are a deliberate change."
  type        = string
}

variable "vpc_id" {
  description = "The VPC the cluster runs in."
  type        = string
}

variable "subnet_ids" {
  description = "Private subnets for the control plane's network interfaces and the nodes."
  type        = list(string)
}

variable "admin_cidrs" {
  description = "Addresses allowed to reach the public API endpoint: the people who run kubectl and Terraform."
  type        = list(string)

  validation {
    condition     = length(var.admin_cidrs) > 0 && !contains(var.admin_cidrs, "0.0.0.0/0")
    error_message = "admin_cidrs must list specific addresses, not 0.0.0.0/0."
  }
}

variable "node_instance_types" {
  description = "Instance types for the node group. More than one helps Spot find capacity."
  type        = list(string)
}

variable "node_capacity_type" {
  description = "ON_DEMAND or SPOT."
  type        = string

  validation {
    condition     = contains(["ON_DEMAND", "SPOT"], var.node_capacity_type)
    error_message = "node_capacity_type must be ON_DEMAND or SPOT."
  }
}

variable "node_count" {
  description = "Fixed number of nodes (no node autoscaling)."
  type        = number
}
