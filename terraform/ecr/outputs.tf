output "repository_url" { value = aws_ecr_repository.this.repository_url }
output "repository_arn" { value = aws_ecr_repository.this.arn }
output "account_id" { value = data.aws_caller_identity.current.account_id }
