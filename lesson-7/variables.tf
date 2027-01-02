variable "region" {
  description = "AWS-регіон"
  type        = string
  default     = "eu-central-1"
}

variable "cluster_name" {
  description = "Назва EKS-кластера"
  type        = string
  default     = "lesson-7-eks"
}
