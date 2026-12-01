#!/usr/bin/env bash
# Writes one person's VPN client configuration (.ovpn), for the AWS VPN Client or any OpenVPN client.
# Usage: scripts/vpn-client-config.sh <user> [output file]   (from the repo root, with AWS_PROFILE set)
# The file contains that person's private key: hand it only to them, and never commit it.
set -euo pipefail

user="$1"
out="${2:-${HOME}/.bagel-vpn/${user}.ovpn}"
layer="live/shared/vpn"

endpoint="$(terraform -chdir="$layer" output -raw client_vpn_endpoint_id)"
pem() { terraform -chdir="$layer" output -json "$1" | jq -r --arg user "$user" '.[$user]'; }

mkdir -p "$(dirname "$out")"
umask 077
{
  aws ec2 export-client-vpn-client-configuration --client-vpn-endpoint-id "$endpoint" --output text
  echo "<cert>"
  pem client_certificates_pem
  echo "</cert>"
  echo "<key>"
  pem client_private_keys_pem
  echo "</key>"
} > "$out"
echo "Wrote ${out}. Import it into the AWS VPN Client (File > Manage profiles > Add profile)."
