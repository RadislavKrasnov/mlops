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
