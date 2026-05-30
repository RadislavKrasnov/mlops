output "state_bucket_name" {
  description = "S3 bucket name used for Terraform remote state."
  value       = aws_s3_bucket.terraform_state.bucket
}

output "state_bucket_arn" {
  description = "S3 bucket ARN used for Terraform remote state."
  value       = aws_s3_bucket.terraform_state.arn
}
