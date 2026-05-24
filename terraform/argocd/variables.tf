variable "project_name" {
  description = "Project name used for tags."
  type        = string
  default     = "dz7-eks-argocd-gitops"
}

variable "aws_region" {
  description = "AWS region where EKS resources exist."
  type        = string
  default     = "us-east-1"
}

variable "aws_profile" {
  description = "AWS CLI profile name."
  type        = string
  default     = "goit-terraform"
}

variable "eks_state_bucket" {
  description = "S3 bucket where EKS Terraform state is stored."
  type        = string
  default     = "dz7-terraform-state-radyslav-krasnov"
}

variable "eks_state_key" {
  description = "S3 key for EKS Terraform state."
  type        = string
  default     = "eks/terraform.tfstate"
}

variable "eks_state_region" {
  description = "AWS region of the S3 bucket with EKS remote state."
  type        = string
  default     = "us-east-1"
}

variable "argocd_namespace" {
  description = "Namespace for ArgoCD."
  type        = string
  default     = "infra-tools"
}

variable "argocd_chart_version" {
  description = "ArgoCD Helm chart version."
  type        = string
  default     = "7.7.5"
}

variable "app_repo_url" {
  description = "Public Git repository with Kubernetes manifests and ArgoCD Application. Replace with your GitHub repo URL."
  type        = string
  default     = "https://github.com/<your-github-login>/goit-argo.git"
}

variable "app_repo_branch" {
  description = "Git branch watched by ArgoCD ApplicationSet. For submission, use lesson-7."
  type        = string
  default     = "lesson-7"
}
