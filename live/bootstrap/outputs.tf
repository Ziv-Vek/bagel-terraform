output "state_bucket" {
  description = "The S3 bucket that holds the state of every other layer."
  value       = aws_s3_bucket.state.bucket
}

output "region" {
  description = "The region of the state bucket."
  value       = var.region
}
