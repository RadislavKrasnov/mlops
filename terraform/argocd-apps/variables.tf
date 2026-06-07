variable "aws_region" { 
    type = string 
    default = "us-east-1" 
}
variable "aws_profile" { 
    type = string 
    default = "default" 
}
variable "cluster_name" { 
    type = string 
    default = "aiops-quality-eks" 
}
variable "argocd_namespace" { 
    type = string 
    default = "infra-tools" 
}
variable "repo_url" { 
    type = string 
    default = "https://gitlab.com/radyslavkrasnoff/mlops.git" 
}
variable "target_revision" { 
    type = string 
    default = "final-project" 
}

variable "kube_prometheus_stack_version" { 
    type = string 
    default = "85.3.2" 
}
variable "loki_chart_version" {
    type = string 
    default = "6.46.0" 
}
variable "promtail_chart_version" { 
    type = string 
    default = "6.17.1" 
}
