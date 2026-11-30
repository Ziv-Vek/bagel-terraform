locals {
  # Pods take addresses from the private subnets (prefix delegation hands them out in /28 blocks),
  # so those get a /19 per zone. The public subnets only hold the ALB and the NAT gateway.
  private_subnets = [for i, _ in var.zone_ids : cidrsubnet(var.cidr, 3, i)]
  public_subnets  = [for i, _ in var.zone_ids : cidrsubnet(var.cidr, 8, 128 + i)]
}

module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "6.9.0"

  name = var.name
  cidr = var.cidr
  azs  = var.zone_ids

  private_subnets = local.private_subnets
  public_subnets  = local.public_subnets

  # One NAT gateway for the whole VPC, to save cost: if its zone fails, the private subnets lose outbound internet.
  enable_nat_gateway = true
  single_nat_gateway = true

  public_subnet_tags  = { "kubernetes.io/role/elb" = "1" }
  private_subnet_tags = { "kubernetes.io/role/internal-elb" = "1" }
}
