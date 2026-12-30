output "s3_bucket_url" {
  description = "URL (доменне ім'я) S3-бакета"
  value       = "https://${aws_s3_bucket.terraform_state.bucket_domain_name}"
}

output "s3_bucket_name" {
  description = "Ім'я S3-бакета"
  value       = aws_s3_bucket.terraform_state.id
}

output "dynamodb_table_name" {
  description = "Ім'я таблиці DynamoDB"
  value       = aws_dynamodb_table.terraform_locks.name
}