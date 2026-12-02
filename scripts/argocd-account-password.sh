#!/usr/bin/env bash
# Sets the password of a local ArgoCD account (from the platform layer's local_accounts) on the cluster
# kubectl points at. Run it once per cluster; both get the same password.
# Usage: scripts/argocd-account-password.sh <account>   (with AWS_PROFILE set, from an address in admin_cidrs)
# The password is generated once into ~/.bagel-argocd/<account>.txt and never printed. The cluster gets
# only its bcrypt hash, made by the ArgoCD CLI inside argocd-server. Hand the password only to that person.
set -euo pipefail

account="$1"
pwfile="${HOME}/.bagel-argocd/${account}.txt"

umask 077
mkdir -p "$(dirname "$pwfile")"
if [ ! -s "$pwfile" ]; then
  LC_ALL=C tr -dc 'A-Za-z0-9' < /dev/urandom | head -c 24 > "$pwfile"
fi
password="$(tr -d '\r\n' < "$pwfile")"

hash="$(kubectl -n argocd exec deploy/argocd-server -- argocd account bcrypt --password "$password" | tr -d '\r\n')"
case "$hash" in
  '$2'*) ;;
  *) echo "argocd-server returned no bcrypt hash" >&2; exit 1 ;;
esac

kubectl -n argocd patch secret argocd-secret --type merge -p "$(printf \
  '{"stringData":{"accounts.%s.password":"%s","accounts.%s.passwordMtime":"%s"}}' \
  "$account" "$hash" "$account" "$(date -u +%Y-%m-%dT%H:%M:%SZ)")" > /dev/null

echo "Set ${account}'s password on $(kubectl config current-context). It's in ${pwfile}."
