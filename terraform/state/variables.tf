variable "aws_region" {
  type    = string
  default = "us-east-1"
}

variable "aws_profile" {
  type    = string
  default = "goit-terraform"
}

variable "state_bucket_name" {
  type    = string
  default = "mlops-terraform-goit-aiops-quality"
}
