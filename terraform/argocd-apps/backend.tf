terraform {
  backend "s3" {
    bucket  = "mlops-terraform-goit-aiops-quality"
    key     = "argocd-apps/terraform.tfstate"
    region  = "us-east-1"
    encrypt = true
    profile = "goit-terraform"
  }
}
