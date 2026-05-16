variable "project_name" {
  description = "Project name used for tags."
  type        = string
  default     = "dz5-eks-vpc-cluster"
}

variable "aws_region" {
  description = "AWS region where VPC resources will be created."
  type        = string
  default     = "us-east-1"
}

variable "aws_profile" {
  description = "AWS CLI profile name."
  type        = string
  default     = "goit-terraform"
}

variable "cluster_name" {
  description = "EKS cluster name. Used for Kubernetes subnet discovery tags."
  type        = string
  default     = "dz5-eks-cluster"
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
  description = "Availability zones used by public and private subnets."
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

variable "enable_nat_gateway" {
  description = "Whether to create NAT Gateway for private subnets. NAT Gateway is not Free Tier; disable only if you understand EKS node limitations."
  type        = bool
  default     = true
}

variable "single_nat_gateway" {
  description = "Use a single NAT Gateway to reduce cost for the homework environment. Production usually uses one NAT Gateway per AZ."
  type        = bool
  default     = true
}
