variable "project_name" {
  description = "Project name used for AWS tags."
  type        = string
  default     = "dz7-eks-argocd-gitops"
}

variable "aws_region" {
  description = "AWS region where the Terraform state bucket will be created."
  type        = string
  default     = "us-east-1"
}

variable "aws_profile" {
  description = "AWS CLI profile name."
  type        = string
  default     = "goit-terraform"
}

variable "state_bucket_name" {
  description = "Globally unique S3 bucket name for Terraform remote state. Example: dz7-terraform-state-radyslav-krasnov"
  type        = string
}
