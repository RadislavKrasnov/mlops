variable "aws_region" {
  description = "AWS region where the EKS cluster is running."
  type        = string
  default     = "us-east-1"
}

variable "aws_profile" {
  description = "Local AWS CLI profile used by Terraform."
  type        = string
  default     = "goit-terraform"
}

variable "cluster_name" {
  description = "EKS cluster name."
  type        = string
  default     = "aiops-quality-eks"
}

variable "argocd_namespace" {
  description = "Namespace where ArgoCD is installed."
  type        = string
  default     = "infra-tools"
}

variable "repo_url" {
  description = "Git repository URL with the Helm chart and manifests. Use HTTPS for GitLab token authentication."
  type        = string
  default     = "https://gitlab.com/<your-username>/aiops-quality-project.git"
}

variable "target_revision" {
  description = "Git branch, tag, or commit used by ArgoCD."
  type        = string
  default     = "final-project"
}

variable "git_username" {
  description = "GitLab Deploy Token username or GitLab username used by ArgoCD to read the repository."
  type        = string
  default     = ""
}

variable "git_token" {
  description = "GitLab Deploy Token or Project/Personal Access Token with read_repository permission."
  type        = string
  default     = ""
  sensitive   = true
}

variable "kube_prometheus_stack_version" {
  description = "kube-prometheus-stack Helm chart version."
  type        = string
  default     = "85.3.2"
}

variable "loki_chart_version" {
  description = "Loki Helm chart version."
  type        = string
  default     = "6.46.0"
}

variable "promtail_chart_version" {
  description = "Promtail Helm chart version."
  type        = string
  default     = "6.17.1"
}
