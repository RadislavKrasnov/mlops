variable "project_name" {
  description = "Project name used for tags."
  type        = string
  default     = "dz5-eks-vpc-cluster"
}

variable "aws_region" {
  description = "AWS region where the state bucket will be created."
  type        = string
  default     = "us-east-1"
}

variable "aws_profile" {
  description = "AWS CLI profile name."
  type        = string
  default     = "goit-terraform"
}

variable "state_bucket_name" {
  description = "Globally unique S3 bucket name for Terraform remote state. Example: radyslav-dz5-tfstate-20260516"
  type        = string
}
