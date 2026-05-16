variable "project_name" {
  description = "Project name used for tags."
  type        = string
  default     = "dz5-eks-vpc-cluster"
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
  default     = "dz5-eks-cluster"
}

variable "cluster_version" {
  description = "Kubernetes version for EKS."
  type        = string
  default     = "1.31"
}

variable "use_remote_state" {
  description = "If true, read VPC outputs from terraform_remote_state. If false, use vpc_id and private_subnet_ids inputs from the root module."
  type        = bool
  default     = true
}

variable "remote_state_bucket" {
  description = "S3 bucket where VPC Terraform state is stored. Required when use_remote_state = true."
  type        = string
  default     = ""
}

variable "remote_state_key" {
  description = "S3 key for the VPC Terraform state."
  type        = string
  default     = "vpc/terraform.tfstate"
}

variable "vpc_id" {
  description = "VPC ID. Used when use_remote_state = false."
  type        = string
  default     = null
}

variable "private_subnet_ids" {
  description = "Private subnet IDs for EKS nodes. Used when use_remote_state = false."
  type        = list(string)
  default     = []
}

variable "node_instance_type" {
  description = "Free Tier-friendly instance type for homework node groups. Note: t3.micro is small for real EKS workloads."
  type        = string
  default     = "t3.micro"
}
