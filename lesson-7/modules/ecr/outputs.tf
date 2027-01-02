output "repository_url" {
  description = "URL створеного ECR-репозиторію"
  value       = aws_ecr_repository.main.repository_url
}

output "repository_name" {
  description = "Назва ECR-репозиторію"
  value       = aws_ecr_repository.main.name
}
