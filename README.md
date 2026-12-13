# Terraform remote state, locking and VPC peering (ap-southeast-1)

```
backend/      S3 bucket + DynamoDB lock table (local state)
main/         two VPCs, peering, two EC2 instances (S3 backend)
modules/vpc/  VPC, subnet, IGW, route table, default route
scripts/      evidence capture and ping tests
evidence/     outputs land here
```

Needs Terraform 1.5+, AWS CLI v2 with credentials from a profile or SSO, and bash (Linux, macOS or WSL). All commands start from the repo root.

## 0. Prepare

```bash
ssh-keygen -t ed25519 -f ~/.ssh/iac-lab          # key stays outside the repo
aws ec2 describe-instance-types --region ap-southeast-1 \
  --filters Name=free-tier-eligible,Values=true \
  --query "InstanceTypes[*].InstanceType" --output text
cp main/terraform.tfvars.example main/terraform.tfvars
curl -4 ifconfig.me                              # put this in my_ip
```

If `t3.micro` is not in the free-tier list, adjust the allowlist in `main/variables.tf`.

## 1. Bootstrap the backend

```bash
terraform -chdir=backend init
terraform -chdir=backend apply
terraform -chdir=backend output -raw backend_hcl > main/backend.hcl
```

## 2. Create with local state, then migrate

This gives you a real migration to show.

```bash
cd main
mv backend.tf backend.tf.off
terraform init
terraform apply 2>&1 | tee ../evidence/00-apply-local.txt   # type yes
mv backend.tf.off backend.tf
terraform init -migrate-state -backend-config=backend.hcl    # type yes
terraform plan -no-color | tee ../evidence/00-plan-after-migration.txt   # "No changes"
```

Terraform will warn that `dynamodb_table` is deprecated. That is expected: the lab asks for DynamoDB locking. Do not add `use_lockfile` for this exercise.

## 3. Lock test (two terminals, both in `main/`)

A plain `apply` with nothing to change never prompts, so it releases the lock at once. Passing `env=locktest` creates a harmless tag diff. **Always answer `no`.**

Terminal 1, leave it at the prompt:

```bash
terraform apply -var='env=locktest'
```

Terminal 2:

```bash
terraform plan -no-color 2>&1 | tee ../evidence/07-lock-error.txt
aws dynamodb scan --table-name "$(terraform -chdir=../backend output -raw table_name)" \
  --region ap-southeast-1 | tee ../evidence/08-lock-scan.txt
```

Then answer `no` in terminal 1.

The scan can show two rows. The one with an `Info` attribute is the lock. The one ending in `-md5` is the state checksum and is always there.

### Stale lock

1. Terminal 1: `terraform apply -var='env=locktest'` and wait at the prompt.
2. Press Ctrl+C twice. At a prompt Terraform often exits cleanly and releases the lock. If so, repeat step 1 and simulate a crash from terminal 2 with `pkill -9 -x terraform` (this kills every Terraform process on your machine).
3. Confirm nothing is still running, then capture the error and unlock:

```bash
pgrep -x terraform || echo "no terraform process running"
terraform plan -no-color 2>&1 | tee ../evidence/09-stale-lock.txt    # copy the ID
terraform force-unlock <LOCK_ID> 2>&1 | tee ../evidence/09-force-unlock.txt
```

`force-unlock` asks for confirmation; type `yes`. Finish with `cd ..`.

## 4. Capture AWS evidence

```bash
scripts/collect-evidence.sh
```

## 5. Connectivity and route-removal test

Give new instances a minute to boot.

```bash
scripts/ping-test.sh 1-before            # 0% packet loss both ways

terraform -chdir=main apply -var='enable_a_to_b_route=false'
scripts/ping-test.sh 2-route-removed     # 100% packet loss both ways

terraform -chdir=main apply
scripts/ping-test.sh 3-restored          # 0% packet loss again
```

One missing route breaks both directions. Without it, VPC-A sends `10.1.0.0/16` to the internet gateway, so B's pings get no replies either.

Check that the failed run shows packet loss and not an SSH error.

## 6. Tear down

Destroy `main` first, since its state lives in the backend.

```bash
terraform -chdir=main destroy
terraform -chdir=backend apply -var='force_destroy=true'
terraform -chdir=backend destroy -var='force_destroy=true'
```

## Troubleshooting

- **SSH times out:** your public IP probably changed. Update `my_ip` and apply again.
- **Instance type rejected by AWS:** re-run the free-tier query in step 0.
