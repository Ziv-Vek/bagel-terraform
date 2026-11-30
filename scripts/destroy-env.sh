#!/usr/bin/env bash
# Destroys one environment's cluster and network in the order that leaves nothing behind:
#   1. Delete the apps that own Ingresses while the Load Balancer Controller and external-dns still
#      run, so the ALB, its target groups and the origin DNS record are removed by their owners.
#   2. terraform destroy: platform -> cluster -> network.
# Usage: scripts/destroy-env.sh dev|prod   (from the repo root, with AWS_PROFILE set and gh logged in)
set -euo pipefail

env_name="${1:-}"
case "$env_name" in
  dev) apps=(bagel-dev bagel-staging) ;;
  prod) apps=(bagel-production) ;;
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

  echo "Waiting for the ALB ${cluster}-public to be deleted."
  for _ in $(seq 1 60); do
    if ! aws elbv2 describe-load-balancers --names "${cluster}-public" --region "$region" >/dev/null 2>&1; then
      echo "The ALB is gone."
      break
    fi
    sleep 10
  done
  if aws elbv2 describe-load-balancers --names "${cluster}-public" --region "$region" >/dev/null 2>&1; then
    echo "The ALB still exists after 10 minutes. Check the Load Balancer Controller's logs before going on." >&2
    exit 1
  fi
  echo "Giving external-dns a minute to remove the origin record."
  sleep 60
fi

GITHUB_TOKEN="$(gh auth token)"
export GITHUB_TOKEN
for layer in platform cluster network; do
  echo "terraform destroy: live/${env_name}/${layer}"
  terraform -chdir="live/${env_name}/${layer}" init -input=false -backend-config=../../backend.hcl >/dev/null
  terraform -chdir="live/${env_name}/${layer}" destroy -input=false -auto-approve
done

echo "Done. Check for leftovers: ALBs, target groups, ENIs, Elastic IPs, controller security groups,"
echo "and the origin-${env_name} and extdns- TXT records in Cloudflare."
