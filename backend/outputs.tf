output "bucket_name" {
  value = aws_s3_bucket.state.id
}

output "table_name" {
  value = aws_dynamodb_table.lock.name
}

output "backend_hcl" {
  description = "Partial backend config for main/"
  value       = <<-EOT
    bucket         = "${aws_s3_bucket.state.id}"
    region         = "${var.region}"
    dynamodb_table = "${aws_dynamodb_table.lock.name}"
  EOT
}
