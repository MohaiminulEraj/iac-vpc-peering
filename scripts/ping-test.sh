#!/usr/bin/env bash
# Usage: scripts/ping-test.sh 1-before | 2-route-removed | 3-restored
# No "set -e": a failing ping is the expected result of the middle run.
set -uo pipefail
cd "$(dirname "$0")/.."
export AWS_PAGER=""

label=${1:?usage: scripts/ping-test.sh <label>}
key=${SSH_KEY:-$HOME/.ssh/iac-lab}
out() { terraform -chdir=main output -raw "$1"; }

A_PUB=$(out ec2_a_public_ip) && A_PRIV=$(out ec2_a_private_ip) &&
  B_PUB=$(out ec2_b_public_ip) && B_PRIV=$(out ec2_b_private_ip) &&
  REGION=$(out region) || exit 1
read -ra RTS <<<"$(terraform -chdir=main output -json route_table_ids | tr -d '[]"' | tr ',' ' ')"
mkdir -p evidence

ping_from() { # ping_from <direction> <ssh ip> <target private ip>
  {
    echo "\$ ssh ec2-user@$2 ping -c 4 $3"
    ssh -i "$key" -o StrictHostKeyChecking=accept-new -o ConnectTimeout=10 \
      "ec2-user@$2" "ping -c 4 -W 2 $3"
  } 2>&1 | tee "evidence/ping-$label-$1.txt"
}

ping_from a-to-b "$A_PUB" "$B_PRIV"
ping_from b-to-a "$B_PUB" "$A_PRIV"

# Proof of which routes existed at the time of this run
aws ec2 describe-route-tables --route-table-ids "${RTS[@]}" --region "$REGION" \
  --query 'RouteTables[].{Table:RouteTableId,Routes:Routes[].[DestinationCidrBlock,GatewayId,VpcPeeringConnectionId,State]}' \
  --output json | tee "evidence/ping-$label-routes.txt"
