# During the FIRST run (the bucket does not exist yet), comment out this block,
# execute `terraform apply`, then uncomment it and run
# `terraform init -migrate-state` (see README.md).
# terraform {
#   backend "s3" {
#     bucket         = "dev311226-terziartem-lesson-7-tfstate"
#     key            = "lesson-7/terraform.tfstate"
#     region         = "eu-central-1"
#     dynamodb_table = "terraform-locks"
#     encrypt        = true
#   }
# }
