provider "aws" {
  region              = var.region
  allowed_account_ids = [var.aws_account_id]

  default_tags {
    tags = {
      Project    = "bagel"
      ManagedBy  = "terraform"
      Repository = "bagel-terraform"
      Layer      = "prod/platform"
    }
  }
}

locals {
  cluster = data.terraform_remote_state.cluster.outputs

  # A fresh token for every call, from the same AWS credentials Terraform uses.
  kubernetes_exec = {
    api_version = "client.authentication.k8s.io/v1beta1"
    command     = "aws"
    args        = ["eks", "get-token", "--cluster-name", local.cluster.cluster_name, "--region", var.region]
  }
}

provider "kubernetes" {
  host                   = local.cluster.cluster_endpoint
  cluster_ca_certificate = base64decode(local.cluster.cluster_certificate_authority_data)

  exec {
    api_version = local.kubernetes_exec.api_version
    command     = local.kubernetes_exec.command
    args        = local.kubernetes_exec.args
  }
}

provider "helm" {
  kubernetes = {
    host                   = local.cluster.cluster_endpoint
    cluster_ca_certificate = base64decode(local.cluster.cluster_certificate_authority_data)
    exec                   = local.kubernetes_exec
  }
}

# The token comes from the GITHUB_TOKEN environment variable.
provider "github" {
  owner = "Ziv-Vek"
}
