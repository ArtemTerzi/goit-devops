variable "bucket_name" {
  description = "Унікальне ім'я S3-бакета для збереження Terraform state"
  type        = string
}

variable "table_name" {
  description = "Ім'я таблиці DynamoDB для блокування state-файлу"
  type        = string
  default     = "terraform-locks"
}