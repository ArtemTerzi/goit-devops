variable "cluster_name" {
  description = "Назва EKS-кластера"
  type        = string
}

variable "kubernetes_version" {
  description = "Версія Kubernetes"
  type        = string
  default     = "1.36"
}

variable "subnet_ids" {
  description = "Підмережі для control plane (публічні + приватні)"
  type        = list(string)
}

variable "node_subnet_ids" {
  description = "Підмережі для робочих вузлів (приватні)"
  type        = list(string)
}

variable "instance_types" {
  description = "Типи EC2-інстансів для вузлів"
  type        = list(string)
  default     = ["t3.medium"]
}

variable "desired_size" {
  description = "Бажана кількість вузлів"
  type        = number
  default     = 2
}

variable "min_size" {
  description = "Мінімальна кількість вузлів"
  type        = number
  default     = 1
}

variable "max_size" {
  description = "Максимальна кількість вузлів"
  type        = number
  default     = 3
}
