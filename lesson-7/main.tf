terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.region
}

# 1. S3 + DynamoDB for remote state
module "s3_backend" {
  source      = "./modules/s3-backend"
  bucket_name = "dev311226-terziartem-lesson-7-tfstate"
  table_name  = "terraform-locks"
}

# 2. Network (VPC)
module "vpc" {
  source             = "./modules/vpc"
  vpc_cidr_block     = "10.0.0.0/16"
  public_subnets     = ["10.0.1.0/24", "10.0.2.0/24", "10.0.3.0/24"]
  private_subnets    = ["10.0.4.0/24", "10.0.5.0/24", "10.0.6.0/24"]
  availability_zones = ["${var.region}a", "${var.region}b", "${var.region}c"]
  vpc_name           = "lesson-7-vpc"
  cluster_name       = var.cluster_name
}

# 3. ECR Repository for the Django Docker Image
module "ecr" {
  source       = "./modules/ecr"
  ecr_name     = "lesson-7-django"
  scan_on_push = true
}

# 4. Kubernetes Cluster (EKS) in this VPC
module "eks" {
  source             = "./modules/eks"
  cluster_name       = var.cluster_name
  kubernetes_version = "1.36"
  # The control plane sees all subnets; nodes reside in private networks (accessing the Internet via NAT)
  subnet_ids      = concat(module.vpc.public_subnet_ids, module.vpc.private_subnet_ids)
  node_subnet_ids = module.vpc.private_subnet_ids

  instance_types = ["t3.medium"]
  desired_size   = 2
  min_size       = 1
  max_size       = 3
}
