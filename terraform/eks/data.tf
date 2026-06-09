data "terraform_remote_state" "vpc" {
  backend = "s3"
  config = {
    bucket  = "mlops-terraform-goit-aiops-quality"
    key     = "vpc/terraform.tfstate"
    region  = "us-east-1"
    profile = "goit-terraform"
  }
}
