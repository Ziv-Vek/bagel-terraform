data "aws_ssoadmin_instances" "this" {}

locals {
  instance_arn      = one(data.aws_ssoadmin_instances.this.arns)
  identity_store_id = one(data.aws_ssoadmin_instances.this.identity_store_ids)
  state_bucket      = "bagel-terraform-state-${var.aws_account_id}"
}

resource "aws_identitystore_user" "this" {
  identity_store_id = local.identity_store_id
  user_name         = var.person.user_name
  display_name      = var.person.first_name

  name {
    given_name  = var.person.first_name
    family_name = var.person.last_name
  }
}

resource "aws_ssoadmin_permission_set" "this" {
  name             = "ProjectCircleReviewer"
  description      = "Reads the whole account, except secret values and the Terraform state"
  instance_arn     = local.instance_arn
  session_duration = "PT8H"
}

resource "aws_ssoadmin_managed_policy_attachment" "read_only" {
  instance_arn       = local.instance_arn
  permission_set_arn = aws_ssoadmin_permission_set.this.arn
  managed_policy_arn = "arn:aws:iam::aws:policy/ReadOnlyAccess"
}

# ReadOnlyAccess can read any S3 object. The state holds the VPN's private keys and the origin header's
# secret, so it stays out of reach, like the values in Secrets Manager.
data "aws_iam_policy_document" "no_secrets" {
  statement {
    sid       = "NoSecretValues"
    effect    = "Deny"
    actions   = ["secretsmanager:GetSecretValue", "secretsmanager:BatchGetSecretValue"]
    resources = ["*"]
  }

  statement {
    sid       = "NoTerraformState"
    effect    = "Deny"
    actions   = ["s3:GetObject*"]
    resources = ["arn:aws:s3:::${local.state_bucket}/*"]
  }
}

resource "aws_ssoadmin_permission_set_inline_policy" "no_secrets" {
  instance_arn       = local.instance_arn
  permission_set_arn = aws_ssoadmin_permission_set.this.arn
  inline_policy      = data.aws_iam_policy_document.no_secrets.json
}

resource "aws_ssoadmin_account_assignment" "this" {
  instance_arn       = local.instance_arn
  permission_set_arn = aws_ssoadmin_permission_set.this.arn
  principal_id       = aws_identitystore_user.this.user_id
  principal_type     = "USER"
  target_id          = var.aws_account_id
  target_type        = "AWS_ACCOUNT"

  depends_on = [
    aws_ssoadmin_managed_policy_attachment.read_only,
    aws_ssoadmin_permission_set_inline_policy.no_secrets,
  ]
}

# Identity Center creates the permission set's IAM role when it's first assigned, with a random suffix.
data "aws_iam_roles" "this" {
  name_regex  = "^AWSReservedSSO_${aws_ssoadmin_permission_set.this.name}_[0-9a-f]+$"
  path_prefix = "/aws-reserved/sso.amazonaws.com/"

  depends_on = [aws_ssoadmin_account_assignment.this]
}

# In each cluster: read everything except Secrets, plus the developers' group from bagel-argo-configs,
# which may also restart and scale the apps in the dev namespace.
resource "aws_eks_access_entry" "this" {
  for_each = toset(var.clusters)

  cluster_name      = each.key
  principal_arn     = one(data.aws_iam_roles.this.arns)
  kubernetes_groups = ["bagel:developers"]
  type              = "STANDARD"
}

resource "aws_eks_access_policy_association" "view" {
  for_each = aws_eks_access_entry.this

  cluster_name  = each.key
  principal_arn = each.value.principal_arn
  policy_arn    = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSViewPolicy"

  access_scope {
    type = "cluster"
  }
}
