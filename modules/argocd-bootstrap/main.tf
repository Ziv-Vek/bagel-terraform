locals {
  # ArgoCD stopped judging an Application by its children's health in 1.8. Without this check, a
  # sync wave of Applications counts as done as soon as the Application objects exist.
  application_health_lua = <<-EOT
    hs = {}
    hs.status = "Progressing"
    hs.message = ""
    if obj.status ~= nil and obj.status.health ~= nil then
      hs.status = obj.status.health.status
      if obj.status.health.message ~= nil then
        hs.message = obj.status.health.message
      end
    end
    return hs
  EOT

  values = {
    dex           = { enabled = false }
    notifications = { enabled = false }

    configs = {
      params = {
        # TLS ends at the load balancer in front of ArgoCD, as for every other app.
        "server.insecure" = true
      }
      cm = merge(
        {
          "timeout.reconciliation"                                 = var.reconciliation_timeout
          "resource.customizations.health.argoproj.io_Application" = local.application_health_lua
        },
        { for account in var.local_accounts : "accounts.${account}" => "login" },
      )
      rbac = {
        "policy.default" = "role:readonly"
        "policy.csv"     = var.rbac_policy_csv
      }
    }
  }
}

locals {
  # The UI on an internal ALB, reachable only over the VPN. TLS ends at the ALB (the wildcard ACM
  # certificate, found by host name); ArgoCD itself serves plain HTTP. external-dns publishes the name.
  ui_values = var.ui == null ? "" : yamlencode({
    global = { domain = var.ui.hostname }
    server = {
      ingress = {
        enabled          = true
        controller       = "generic"
        ingressClassName = "alb"
        hostname         = var.ui.hostname
        annotations = {
          "alb.ingress.kubernetes.io/scheme"                              = "internal"
          "alb.ingress.kubernetes.io/target-type"                         = "ip"
          "alb.ingress.kubernetes.io/group.name"                          = "internal"
          "alb.ingress.kubernetes.io/load-balancer-name"                  = var.ui.load_balancer_name
          "alb.ingress.kubernetes.io/security-groups"                     = var.ui.security_group_name
          "alb.ingress.kubernetes.io/manage-backend-security-group-rules" = "true"
          "alb.ingress.kubernetes.io/listen-ports"                        = "[{\"HTTP\": 80}, {\"HTTPS\": 443}]"
          "alb.ingress.kubernetes.io/ssl-redirect"                        = "443"
          "alb.ingress.kubernetes.io/ssl-policy"                          = "ELBSecurityPolicy-TLS13-1-2-2021-06"
          "alb.ingress.kubernetes.io/healthcheck-path"                    = "/healthz"
          "external-dns.kubernetes.io/hostname"                           = var.ui.hostname
        }
      }
    }
  })
}

resource "helm_release" "argocd" {
  name             = "argocd"
  repository       = "https://argoproj.github.io/argo-helm"
  chart            = "argo-cd"
  version          = var.chart_version
  namespace        = "argocd"
  create_namespace = true

  values = compact([yamlencode(local.values), local.ui_values])
}

# One read-only deploy key per repository and cluster: ArgoCD can read the repo and nothing else.
resource "tls_private_key" "repository" {
  for_each = toset(var.repositories)

  algorithm = "ED25519"
}

resource "github_repository_deploy_key" "repository" {
  for_each = toset(var.repositories)

  repository = each.key
  title      = "argocd-${var.cluster_name}"
  key        = tls_private_key.repository[each.key].public_key_openssh
  read_only  = true
}

resource "kubernetes_secret_v1" "repository" {
  for_each = toset(var.repositories)

  metadata {
    name      = "repo-${each.key}"
    namespace = helm_release.argocd.namespace
    labels = {
      "argocd.argoproj.io/secret-type" = "repository"
    }
  }

  data = {
    type          = "git"
    url           = "git@github.com:${var.github_owner}/${each.key}.git"
    sshPrivateKey = tls_private_key.repository[each.key].private_key_openssh
  }
}
