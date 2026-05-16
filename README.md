# EKS VPC Cluster Terraform Project

This project creates AWS infrastructure for running ML services in Kubernetes.

It creates:

- VPC using `terraform-aws-modules/vpc/aws`
- EKS cluster using `terraform-aws-modules/eks/aws`
- Two EKS managed node groups
- Remote Terraform state in S3

## Project Structure

```text
eks-vpc-cluster/
├── main.tf
├── variables.tf
├── outputs.tf
├── terraform.tf
├── backend.tf
├── terraform.tfvars
├── vpc/
│   ├── main.tf
│   ├── variables.tf
│   ├── outputs.tf
│   ├── terraform.tf
│   └── backend.tf
├── eks/
│   ├── main.tf
│   ├── variables.tf
│   ├── outputs.tf
│   ├── terraform.tf
│   ├── backend.tf
│   └── data.tf
└── README.md
````

## Requirements

Before running the project, install:

* Terraform
* AWS CLI
* kubectl

Configure AWS CLI:

```bash
aws configure --profile goit-terraform
```

Check access:

```bash
aws sts get-caller-identity --profile goit-terraform
```

## Configure Variables

Copy example variables file:

```bash
cp terraform.tfvars.example terraform.tfvars
```

Edit `terraform.tfvars`:

```hcl
aws_region   = "us-east-1"
aws_profile  = "goit-terraform"
cluster_name = "dz5-eks-cluster"

vpc_name = "dz5-vpc"
vpc_cidr = "10.0.0.0/16"

azs = ["us-east-1a", "us-east-1b"]

public_subnets  = ["10.0.1.0/24", "10.0.2.0/24"]
private_subnets = ["10.0.3.0/24", "10.0.4.0/24"]
```

## Create Infrastructure

Run all commands from the root project directory:

```bash
terraform init
terraform plan
terraform apply
```

Confirm with:

```bash
yes
```

Terraform will create the VPC and EKS cluster from the root `main.tf`.

## Connect to EKS Cluster

After `terraform apply`, update kubeconfig:

```bash
aws eks --region us-east-1 update-kubeconfig \
  --name dz5-eks-cluster \
  --profile goit-terraform
```

Check cluster nodes:

```bash
kubectl get nodes
```

Check node labels:

```bash
kubectl get nodes --show-labels
```

## Destroy Infrastructure

After checking the task, delete all created AWS resources:

```bash
terraform destroy
```

Confirm with:

```bash
yes
```

## Notes

* Do not leave EKS, NAT Gateway, or EC2 nodes running after testing.
* AWS resources may create costs if they are not destroyed.
* The project uses official Terraform modules for both VPC and EKS.
* The root `main.tf` is the main entry point for creating the infrastructure.

```
```
