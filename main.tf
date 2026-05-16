module "vpc" {
  source = "./vpc"

  project_name       = var.project_name
  aws_region         = var.aws_region
  aws_profile        = var.aws_profile
  cluster_name       = var.cluster_name
  vpc_name           = var.vpc_name
  vpc_cidr           = var.vpc_cidr
  availability_zones = var.availability_zones
  public_subnets     = var.public_subnets
  private_subnets    = var.private_subnets
}

module "eks" {
  source = "./eks"

  project_name       = var.project_name
  aws_region         = var.aws_region
  aws_profile        = var.aws_profile
  cluster_name       = var.cluster_name
  cluster_version    = var.cluster_version
  node_instance_type = var.node_instance_type

  use_remote_state   = false
  vpc_id             = module.vpc.vpc_id
  private_subnet_ids = module.vpc.private_subnets
}
