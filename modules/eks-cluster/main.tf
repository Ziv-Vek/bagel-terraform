module "eks" {
  source  = "terraform-aws-modules/eks/aws"
  version = "21.30.2"

  name               = var.name
  kubernetes_version = var.kubernetes_version

  vpc_id     = var.vpc_id
  subnet_ids = var.subnet_ids

  # Nodes and pods reach the API privately. The public endpoint is only for the people who run
  # kubectl and Terraform, so it's limited to their addresses.
  endpoint_private_access      = true
  endpoint_public_access       = true
  endpoint_public_access_cidrs = var.admin_cidrs

  # Access entries only, no aws-auth ConfigMap. The SSO role that runs Terraform becomes cluster admin.
  authentication_mode                      = "API"
  enable_cluster_creator_admin_permissions = true

  # Add-ons get AWS access through Pod Identity, so no OIDC provider for IRSA.
  enable_irsa = false

  encryption_config               = { resources = ["secrets"] }
  kms_key_deletion_window_in_days = 7

  enabled_log_types                      = ["audit"]
  cloudwatch_log_group_retention_in_days = 3

  addons = {
    vpc-cni = {
      # Before the nodes, so they start with prefix delegation and its higher pod limit.
      before_compute = true
      configuration_values = jsonencode({
        enableNetworkPolicy = "true"
        env = {
          ENABLE_PREFIX_DELEGATION = "true"
          WARM_PREFIX_TARGET       = "1"
        }
      })
    }
    kube-proxy             = { before_compute = true }
    eks-pod-identity-agent = { before_compute = true }
    coredns                = {}
  }

  eks_managed_node_groups = {
    default = {
      instance_types = var.node_instance_types
      capacity_type  = var.node_capacity_type
      min_size       = var.node_count
      max_size       = var.node_count
      desired_size   = var.node_count

      # Instances are named after the node group ("default") unless told otherwise. This names
      # them after the cluster instead; every instance in the group gets the same Name.
      launch_template_tags = { Name = "${var.name}-node" }
    }
  }
}
