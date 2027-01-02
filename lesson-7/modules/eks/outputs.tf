output "cluster_name" {
  description = "Назва EKS-кластера"
  value       = aws_eks_cluster.main.name
}

output "cluster_endpoint" {
  description = "API endpoint кластера"
  value       = aws_eks_cluster.main.endpoint
}

output "cluster_version" {
  description = "Версія Kubernetes"
  value       = aws_eks_cluster.main.version
}

output "node_group_name" {
  description = "Назва групи вузлів"
  value       = aws_eks_node_group.main.node_group_name
}
