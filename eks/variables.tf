variable "project_name" {
  description = "Project name used for tags."
  type        = string
  default     = "dz7-eks-argocd-gitops"
}

variable "aws_region" {
  description = "AWS region where EKS resources will be created."
  type        = string
  default     = "us-east-1"
}

variable "aws_profile" {
  description = "AWS CLI profile name."
  type        = string
  default     = "goit-terraform"
}

variable "cluster_name" {
  description = "EKS cluster name."
  type        = string
  default     = "dz7-eks-cluster"
}

variable "cluster_version" {
  description = "Kubernetes version for EKS."
  type        = string
  default     = "1.31"
}

variable "vpc_state_bucket" {
  description = "S3 bucket where VPC Terraform state is stored."
  type        = string
  default     = "dz7-terraform-state-radyslav-krasnov"
}

variable "vpc_state_key" {
  description = "S3 key for VPC Terraform state."
  type        = string
  default     = "vpc/terraform.tfstate"
}

variable "vpc_state_region" {
  description = "AWS region of the S3 bucket with VPC remote state."
  type        = string
  default     = "us-east-1"
}

variable "node_instance_type" {
  description = "Small homework-friendly EKS node instance type. t3.micro is small for real workloads but acceptable for learning."
  type        = string
  default     = "t3.micro"
}
