data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

locals {
  account_id = data.aws_caller_identity.current.account_id
  region     = data.aws_region.current.region

  reader_role_names = { for key, _ in var.secret_readers : key => "${var.cluster_name}-secrets-${key}" }
  reader_role_arns  = { for key, name in local.reader_role_names : key => "arn:aws:iam::${local.account_id}:role/${name}" }
}

module "aws_load_balancer_controller" {
  source  = "terraform-aws-modules/eks-pod-identity/aws"
  version = "2.11.0"

  name            = "${var.cluster_name}-aws-load-balancer-controller"
  use_name_prefix = false

  attach_aws_lb_controller_policy = true
  # The module's default policy name is fixed, so a second cluster in the account would collide.
  aws_lb_controller_policy_name = "${var.cluster_name}-aws-load-balancer-controller"

  associations = {
    this = {
      cluster_name    = var.cluster_name
      namespace       = "kube-system"
      service_account = "aws-load-balancer-controller"
    }
  }
}

# ESO's own role can read no secret. It can only assume the reader roles below, and each namespace's
# SecretStore names the one reader it may use, so a namespace reads only its own environment's secrets.
module "external_secrets" {
  source  = "terraform-aws-modules/eks-pod-identity/aws"
  version = "2.11.0"

  name            = "${var.cluster_name}-external-secrets"
  use_name_prefix = false

  attach_custom_policy = true
  policy_statements = [
    {
      sid       = "AssumeSecretReaders"
      actions   = ["sts:AssumeRole", "sts:TagSession"]
      resources = values(local.reader_role_arns)
    }
  ]

  associations = {
    this = {
      cluster_name    = var.cluster_name
      namespace       = "external-secrets"
      service_account = "external-secrets"
    }
  }
}

resource "aws_iam_role" "secrets_reader" {
  for_each = var.secret_readers

  name        = local.reader_role_names[each.key]
  description = "Read-only access to the secrets under ${each.value}, assumed by External Secrets for one SecretStore."

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect    = "Allow"
        Principal = { AWS = module.external_secrets.iam_role_arn }
        Action    = ["sts:AssumeRole", "sts:TagSession"]
      }
    ]
  })
}

resource "aws_iam_role_policy" "secrets_reader" {
  for_each = var.secret_readers

  name = "read-secrets"
  role = aws_iam_role.secrets_reader[each.key].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["secretsmanager:GetSecretValue", "secretsmanager:DescribeSecret"]
        Resource = "arn:aws:secretsmanager:${local.region}:${local.account_id}:secret:${each.value}*"
      }
    ]
  })
}
