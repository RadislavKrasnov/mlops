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
variable "cluster_version" { 
    type = string 
    default = "1.31" 
}
variable "node_instance_type" { 
    type = string 
    default = "t3.medium" 
}
