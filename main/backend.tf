# Backend blocks cannot use variables. bucket, region and dynamodb_table are
# supplied with: terraform init -backend-config=backend.hcl
terraform {
  backend "s3" {
    key     = "iac/vpc-peering/terraform.tfstate"
    encrypt = true
  }
}
