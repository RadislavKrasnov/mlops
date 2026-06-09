variable "aws_region" { 
    type = string 
    default = "us-east-1" 
}
variable "aws_profile" { 
    type = string
    default = "goit-terraform"
}
variable "cluster_name" { 
    type = string 
    default = "aiops-quality-eks" 
}
variable "vpc_cidr" { 
    type = string 
    default = "10.0.0.0/16" 
}
variable "azs" { 
    type = list(string) 
    default = ["us-east-1a", "us-east-1b"] 
}
