#!/usr/bin/env bash
# Destroys one environment's cluster and network in the order that leaves nothing behind:
#   1. Delete everything that owns an Ingress (the bagel apps and ArgoCD's UI) while the Load Balancer
#      Controller and external-dns still run, so the ALBs, their target groups and DNS records are
#      removed by their owners.
#   2. terraform destroy: vpn-link -> platform -> cluster -> network. The internal ALB used vpn-link's
#      security group, so vpn-link can only go once that ALB is gone.
# Usage: scripts/destroy-env.sh dev|prod   (from the repo root, with AWS_PROFILE set and gh logged in)
set -euo pipefail

env_name="${1:-}"
case "$env_name" in
  dev) apps=(bagel-dev bagel-staging); albs=(bagel-dev-public bagel-staging-public argocd-dev-internal) ;;
  prod) apps=(bagel-production); albs=(bagel-prod-public argocd-prod-internal) ;;
  *) echo "Usage: $0 dev|prod" >&2; exit 2 ;;
esac
cluster="bagel-${env_name}"
region="us-east-1"

read -r -p "This destroys ${cluster}, its network and its ArgoCD. Type the cluster name to go on: " answer
[ "$answer" = "$cluster" ] || { echo "Stopped."; exit 1; }

kubeconfig="$(mktemp)"
trap 'rm -f "$kubeconfig"' EXIT
export KUBECONFIG="$kubeconfig"

if aws eks describe-cluster --name "$cluster" --region "$region" >/dev/null 2>&1; then
  aws eks update-kubeconfig --name "$cluster" --region "$region" --kubeconfig "$kubeconfig" >/dev/null

  echo "Stopping the root app, so it doesn't recreate what's deleted next."
  kubectl -n argocd delete application root --ignore-not-found --wait=true

  for app in "${apps[@]}"; do
    if kubectl -n argocd get application "$app" >/dev/null 2>&1; then
      echo "Deleting ${app} and everything it deployed."
      kubectl -n argocd patch application "$app" --type merge \
        -p '{"metadata":{"finalizers":["resources-finalizer.argocd.argoproj.io"]}}'
      kubectl -n argocd delete application "$app" --wait=true --timeout=10m
    fi
  done

  echo "Deleting ArgoCD's UI Ingress (Terraform would only uninstall it after the controller is gone)."
  kubectl -n argocd delete ingress argocd-server --ignore-not-found --wait=true

  for alb in "${albs[@]}"; do
    echo "Waiting for the ALB ${alb} to be deleted."
    for _ in $(seq 1 60); do
      if ! aws elbv2 describe-load-balancers --names "$alb" --region "$region" >/dev/null 2>&1; then
        echo "${alb} is gone."
        break
      fi
      sleep 10
    done
    if aws elbv2 describe-load-balancers --names "$alb" --region "$region" >/dev/null 2>&1; then
      echo "${alb} still exists after 10 minutes. Check the Load Balancer Controller's logs before going on." >&2
      exit 1
    fi
  done
  echo "Giving external-dns a minute to remove the DNS records."
  sleep 60
fi

GITHUB_TOKEN="$(gh auth token)"
export GITHUB_TOKEN
for layer in vpn-link platform cluster network; do
  echo "terraform destroy: live/${env_name}/${layer}"
  terraform -chdir="live/${env_name}/${layer}" init -input=false -backend-config=../../backend.hcl >/dev/null
  terraform -chdir="live/${env_name}/${layer}" destroy -input=false -auto-approve
done

echo "Done. Check for leftovers: ALBs, target groups, ENIs, Elastic IPs, controller security groups,"
echo "and the origin-${env_name}, argocd-${env_name} and extdns- TXT records in Cloudflare."
