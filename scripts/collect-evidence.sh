#!/usr/bin/env bash
# Read-only captures. Run after the migration and the full apply.
set -euo pipefail
cd "$(dirname "$0")/.."
export AWS_PAGER=""
mkdir -p evidence

REGION=$(terraform -chdir=main output -raw region)
BUCKET=$(terraform -chdir=backend output -raw bucket_name)
TABLE=$(terraform -chdir=backend output -raw table_name)
PCX=$(terraform -chdir=main output -raw peering_connection_id)
KEY=iac/vpc-peering/terraform.tfstate
read -ra RTS <<<"$(terraform -chdir=main output -json route_table_ids | tr -d '[]"' | tr ',' ' ')"
read -ra IDS <<<"$(terraform -chdir=main output -json instance_ids | tr -d '[]"' | tr ',' ' ')"

run() { # run <file> <command...>
  local file="evidence/$1"
  shift
  { echo "\$ $*"; "$@"; echo; } 2>&1 | tee -a "$file"
}

rm -f evidence/0[1-6]-*.txt

run 01-s3-state.txt aws s3api list-object-versions --bucket "$BUCKET" --prefix "$KEY" --region "$REGION"
run 01-s3-state.txt aws s3api head-object --bucket "$BUCKET" --key "$KEY" --region "$REGION"
run 02-s3-config.txt aws s3api get-bucket-versioning --bucket "$BUCKET" --region "$REGION"
run 02-s3-config.txt aws s3api get-bucket-encryption --bucket "$BUCKET" --region "$REGION"
run 02-s3-config.txt aws s3api get-public-access-block --bucket "$BUCKET" --region "$REGION"
run 03-dynamodb-table.txt aws dynamodb describe-table --table-name "$TABLE" --region "$REGION"
run 04-peering.txt aws ec2 describe-vpc-peering-connections --vpc-peering-connection-ids "$PCX" --region "$REGION"
run 05-route-tables.txt aws ec2 describe-route-tables --route-table-ids "${RTS[@]}" --region "$REGION"
run 06-instances.txt aws ec2 describe-instances --instance-ids "${IDS[@]}" --region "$REGION" \
  --query 'Reservations[].Instances[].{Name:Tags[?Key==`Name`]|[0].Value,Id:InstanceId,Type:InstanceType,State:State.Name,Private:PrivateIpAddress,Public:PublicIpAddress}' \
  --output table
