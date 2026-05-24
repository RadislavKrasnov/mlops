# EKS + ArgoCD GitOps

This project is organized into separate Terraform layers so the Terraform state bucket is created independently from the infrastructure that uses it.

## Project structure

```text
project/
├── state/
│   └── creates S3 bucket for Terraform state
├── vpc/
│   └── uses S3 backend
├── eks/
│   └── uses S3 backend and reads VPC remote state
├── terraform/
│   └── argocd/
│       └── uses S3 backend and reads EKS remote state
└── goit-argo/
    └── GitOps manifests for ArgoCD
```

## Important idea

The `state/` layer is intentionally separate and local. It creates the S3 bucket for Terraform remote state.

The other layers use that bucket:

- `vpc/` stores state in `vpc/terraform.tfstate`
- `eks/` stores state in `eks/terraform.tfstate`
- `terraform/argocd/` stores state in `argocd/terraform.tfstate`

Do not destroy the `state/` layer before destroying ArgoCD, EKS, and VPC. Usually, keep the state bucket after the homework because it is cheap and protects your Terraform state.

## Before running

Install:

- Terraform
- AWS CLI
- kubectl
- Helm
- Git

Configure AWS CLI:

```bash
aws configure --profile goit-terraform
```

Check access:

```bash
aws sts get-caller-identity --profile goit-terraform
```

## Step 1. Create the Terraform state bucket

Go to the state layer:

```bash
cd state
cp terraform.tfvars.example terraform.tfvars
```

Edit `terraform.tfvars` and choose a globally unique bucket name:

```hcl
state_bucket_name = "dz7-terraform-state-radyslav-krasnov"
```

Create the bucket:

```bash
terraform init
terraform plan
terraform apply
```

Confirm with `yes`.

## Step 2. Update backend files if needed

The following files must use the same bucket name as `state_bucket_name`:

```text
vpc/backend-vpc.hcl
eks/backend-eks.hcl
terraform/argocd/backend-argocd.hcl
```

By default, they use:

```text
dz7-terraform-state-radyslav-krasnov
```

If you changed the bucket name, update these files.

## Step 3. Create VPC

```bash
cd ../vpc
cp terraform.tfvars.example terraform.tfvars
terraform init -backend-config=backend-vpc.hcl
terraform plan
terraform apply
```

Check outputs:

```bash
terraform output
```

## Step 4. Create EKS cluster

```bash
cd ../eks
cp terraform.tfvars.example terraform.tfvars
terraform init -backend-config=backend-eks.hcl
terraform plan
terraform apply
```

Configure kubectl:

```bash
aws eks --region us-east-1 update-kubeconfig \
  --name dz7-eks-cluster \
  --profile goit-terraform
```

Check nodes:

```bash
kubectl get nodes
```

## Step 5. Create GitHub repository for GitOps manifests

Create a public GitHub repository named:

```text
goit-argo
```

Push the prepared GitOps folder:

```bash
cd ../goit-argo
git init
git checkout -b lesson-7
git remote add origin https://github.com/<your-github-login>/goit-argo.git
git add .
git commit -m "lesson-7: add GitOps manifests"
git push -u origin lesson-7
```

## Step 6. Install ArgoCD through Terraform

Go to the ArgoCD Terraform layer:

```bash
cd ../terraform/argocd
cp terraform.tfvars.example terraform.tfvars
```

Edit `terraform.tfvars` and replace the GitHub URL:

```hcl
app_repo_url = "https://github.com/<your-github-login>/goit-argo.git"
app_repo_branch = "lesson-7"
```

Apply Terraform:

```bash
terraform init -backend-config=backend-argocd.hcl
terraform plan
terraform apply
```

## Step 7. Check ArgoCD

```bash
kubectl get pods -n infra-tools
kubectl get applicationsets -n infra-tools
kubectl get applications -n infra-tools
```

Expected result:

- ArgoCD pods are running in `infra-tools`.
- `namespaces-appset` exists.
- Applications such as `ns-application`, `ns-infra-tools`, and `mlflow` appear.

## Step 8. Open ArgoCD UI

Get the initial admin password:

```bash
kubectl -n infra-tools get secret argocd-initial-admin-secret \
  -o jsonpath="{.data.password}" | base64 -d
 echo
```

Port-forward ArgoCD UI:

```bash
kubectl port-forward svc/argocd-server -n infra-tools 8080:80
```

Open:

```text
http://localhost:8080
```

Login:

```text
username: admin
password: value from the command above
```

## Step 9. Check deployed workloads

```bash
kubectl get ns
kubectl get pods -n application
kubectl get svc -n application
```

You should see Nginx and MLflow-related resources in the `application` namespace.

## Step 10. Open MLflow UI

Check service name and port:

```bash
kubectl get svc -n application
```

Then port-forward. Example:

```bash
kubectl port-forward -n application svc/mlflow 5000:5000
```

Open:

```text
http://localhost:5000
```

If the service uses port `80`, use:

```bash
kubectl port-forward -n application svc/mlflow 5000:80
```

## Safe destroy order

Destroy in this order.

### 1. Destroy ArgoCD first

```bash
cd terraform/argocd
terraform destroy
```

Why: ArgoCD is installed inside EKS. If EKS is destroyed first, Terraform may not be able to uninstall the Helm release cleanly.

### 2. Destroy EKS

```bash
cd ../../eks
terraform destroy
```

Why: this removes the expensive EKS control plane and worker nodes.

### 3. Destroy VPC

```bash
cd ../vpc
terraform destroy
```

Why: this removes networking resources, including NAT Gateway.

### 4. Usually keep the state bucket

Do not destroy `state/` unless you are completely finished.

If you really want to destroy it:

```bash
cd ../state
terraform destroy
```

Because bucket versioning is enabled, you may need to empty all object versions before AWS allows the bucket to be deleted.
