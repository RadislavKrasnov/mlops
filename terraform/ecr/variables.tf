variable "aws_region" { 
    type = string 
    default = "us-east-1" 
}

variable "aws_profile" { 
    type = string 
    default = "goit-terraform" 
}
variable "repository_name" {
    type = string 
    default = "aiops-quality-project" 
}
variable "image_tag_mutability" {
    type = string 
    default = "MUTABLE" 
}
variable "scan_on_push" { 
    type = bool 
    default = true 
}
