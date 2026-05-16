variable "project_name" {
  description = "Project name used for tags."
  type        = string
  default     = "dz5-eks-vpc-cluster"
}

variable "aws_region" {
  description = "AWS region."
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

variable "vpc_name" {
  description = "VPC name."
  type        = string
  default     = "dz5-vpc"
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC."
  type        = string
  default     = "10.0.0.0/16"
}

variable "availability_zones" {
  description = "Availability zones."
  type        = list(string)
  default     = ["us-east-1a", "us-east-1b"]
}

variable "public_subnets" {
  description = "CIDR blocks for public subnets."
  type        = list(string)
  default     = ["10.0.1.0/24", "10.0.2.0/24"]
}

variable "private_subnets" {
  description = "CIDR blocks for private subnets."
  type        = list(string)
  default     = ["10.0.11.0/24", "10.0.12.0/24"]
}

variable "node_instance_type" {
  description = "Free Tier-friendly EKS node instance type."
  type        = string
  default     = "t3.micro"
}
