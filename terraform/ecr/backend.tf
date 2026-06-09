terraform {
  backend "s3" {
    bucket  = "mlops-terraform-goit-aiops-quality"
    key     = "ecr/terraform.tfstate"
    region  = "us-east-1"
    encrypt = true
    profile = "goit-terraform"
  }
}
