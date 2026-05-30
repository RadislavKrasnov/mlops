# MLOps Experiments: MLflow + PushGateway + Grafana

This project implements an MLOps experiment tracking workflow with:

* **MLflow** for experiment tracking;
* **MinIO** as S3-compatible artifact storage;
* **PostgreSQL** as the MLflow backend metadata database;
* **Prometheus PushGateway** for publishing experiment metrics;
* **Grafana** for visualizing pushed metrics;
* **ArgoCD** for declarative GitOps deployment;
* **Terraform** for AWS infrastructure and ArgoCD installation.

The task goal is to run several ML experiments with different parameters, log results to MLflow, automatically select the best model, push key metrics to PushGateway, and visualize them in Grafana.

---

## 1. Architecture Overview

```text
Local Python script
        |
        | logs parameters, metrics, models
        v
MLflow Tracking Server
        |
        | stores metadata
        v
PostgreSQL

MLflow Tracking Server
        |
        | stores model artifacts
        v
MinIO bucket: mlflow-artifacts

Local Python script
        |
        | pushes mlflow_accuracy and mlflow_loss
        v
Prometheus PushGateway
        |
        | scraped by Prometheus
        v
Grafana Explore
```

---

## 2. Important Infrastructure Decisions

This project uses two important best practices.

### 2.1 Terraform state is separated from infrastructure

The `state/` layer creates an S3 bucket for storing Terraform remote state.

This layer is separated from the infrastructure itself to avoid deleting the Terraform state bucket during normal infrastructure cleanup.

The recommended destroy order is:

```text
1. terraform/argocd-apps
2. terraform/argocd
3. eks
4. vpc
5. state — optional, only if full cleanup is required
```


### 2.2 ArgoCD core and ArgoCD applications are separated

ArgoCD is installed in two Terraform layers:

```text
terraform/argocd       -> installs ArgoCD namespace and Helm release
terraform/argocd-apps  -> creates ArgoCD ApplicationSet
```

This avoids a common problem where Terraform tries to create ArgoCD `Application` or `ApplicationSet` resources before ArgoCD CRDs are installed.

---

## 3. Project Structure

```text
mlops/
├── state/                         # creates S3 bucket for Terraform state
├── vpc/                           # creates AWS VPC
├── eks/                           # creates AWS EKS cluster
├── terraform/
│   ├── argocd/                    # installs ArgoCD only
│   └── argocd-apps/               # creates ArgoCD ApplicationSet only
├── goit-argo/                     # GitOps manifests watched by ArgoCD
│   └── namespaces/
│       ├── application/
│       │   ├── ns.yaml
│       │   ├── minio.yaml
│       │   ├── postgres.yaml
│       │   └── mlflow.yaml
│       └── monitoring/
│           ├── ns.yaml
│           └── pushgateway.yaml
├── experiments/
│   ├── .env.example
│   ├── requirements.txt
│   └── train_and_push.py
├── best_model/                    # generated after successful script execution
├── screenshots/
│   ├── argocd-applications-deployed.png
│   ├── grafana-explore.png
│   ├── minio-mode-artefact.png
│   ├── mlflow-models-logged.png
│   ├── prometheus-targets.png
│   └── pushgateway-metrics.png
└── README.md
```

---

## 4. Deployed Components

| Component              | Namespace        | Deployment Method            | Purpose                            |
| ---------------------- | ---------------- | ---------------------------- | ---------------------------------- |
| ArgoCD                 | `argocd`         | Terraform Helm release       | GitOps controller                  |
| MinIO                  | `application`    | ArgoCD Helm Application      | S3-compatible artifact storage     |
| PostgreSQL             | `application`    | ArgoCD Helm Application      | MLflow metadata database           |
| MLflow Tracking Server | `application`    | ArgoCD Helm Application      | Experiment tracking UI and API     |
| Prometheus PushGateway | `monitoring`     | ArgoCD Helm Application      | Receives pushed experiment metrics |
| Grafana                | monitoring stack | Helm / previous lesson setup | Visualizes Prometheus metrics      |

---

## 5. Prerequisites

Required tools:

```bash
aws --version
terraform version
kubectl version --client
helm version
python3 --version
```

AWS credentials must be configured:

```bash
aws configure
```

Check AWS access:

```bash
aws sts get-caller-identity
```

---

## 6. Create Terraform State Bucket

Go to the `state` folder:

```bash
cd state
cp terraform.tfvars.example terraform.tfvars
```

Edit `terraform.tfvars` and set a globally unique bucket name:

```hcl
state_bucket_name = "your-unique-terraform-state-bucket"
```

Apply:

```bash
terraform init
terraform plan
terraform apply
```

After the bucket is created, update the same bucket name in:

```text
vpc/backend-vpc.hcl
eks/backend-eks.hcl
terraform/argocd/backend-argocd.hcl
terraform/argocd-apps/backend-argocd-apps.hcl
```

---

## 7. Create VPC

```bash
cd ../vpc
cp terraform.tfvars.example terraform.tfvars
terraform init -backend-config=backend-vpc.hcl
terraform plan
terraform apply
```

---

## 8. Create EKS Cluster

```bash
cd ../eks
cp terraform.tfvars.example terraform.tfvars
terraform init -backend-config=backend-eks.hcl
terraform plan
terraform apply
```

Configure local Kubernetes access:

```bash
aws eks --region us-east-1 update-kubeconfig \
  --name dz7-eks-cluster \
  --profile goit-terraform
```

Check that Kubernetes nodes are available:

```bash
kubectl get nodes
```

Expected result:

```text
NAME                                           STATUS   ROLES    AGE   VERSION
ip-...compute.internal                         Ready    <none>   ...   ...
```

---

## 9. Push GitOps Manifests

Create a GitHub repository, for example:

```text
goit-argo
```

Push the `goit-argo/` directory to branch `master`:

```bash
cd ../goit-argo
git init
git remote add origin https://github.com/<your-github-login>/goit-argo.git
git add .
git commit -m "master: add mlflow and pushgateway gitops manifests"
git push -u origin master
```

---

## 10. Install ArgoCD Core

Go to the ArgoCD Terraform layer:

```bash
cd ../terraform/argocd
cp terraform.tfvars.example terraform.tfvars
```

Edit `terraform.tfvars`:

```hcl
app_repo_url    = "https://github.com/<your-github-login>/goit-argo.git"
app_repo_branch = "master"
```

Apply:

```bash
terraform init -backend-config=backend-argocd.hcl
terraform plan
terraform apply
```

Check ArgoCD pods:

```bash
kubectl get pods -n argocd
```

Expected result:

```text
argocd-application-controller-...   Running
argocd-applicationset-controller... Running
argocd-dex-server-...               Running
argocd-redis-...                    Running
argocd-repo-server-...              Running
argocd-server-...                   Running
```

---

## 11. Create ArgoCD ApplicationSet

This step must be executed only after ArgoCD is installed and healthy.

```bash
cd ../argocd-apps
cp terraform.tfvars.example terraform.tfvars
```

Edit `terraform.tfvars`:

```hcl
app_repo_url    = "https://github.com/<your-github-login>/goit-argo.git"
app_repo_branch = "master"
```

Apply:

```bash
terraform init -backend-config=backend-argocd-apps.hcl
terraform plan
terraform apply
```

Check ArgoCD applications:

```bash
kubectl get applications -n argocd
kubectl get applicationsets -n argocd
```

Expected applications:

```text
ns-application
ns-monitoring
```

Because the ApplicationSet uses recursive directory processing, the ArgoCD Application manifests inside the folders are also applied:

```text
minio
mlflow-postgres
mlflow
prometheus-pushgateway
```

---

## 12. Verify MLflow and PushGateway in the Cluster

Check the `application` namespace:

```bash
kubectl get pods -n application
kubectl get svc -n application
```

Expected components:

```text
minio
mlflow-postgres-postgresql
mlflow
```

Check the `monitoring` namespace:

```bash
kubectl get pods -n monitoring
kubectl get svc -n monitoring
```

Expected component:

```text
pushgateway-prometheus-pushgateway
```

---

## 13. Open ArgoCD UI

Port-forward ArgoCD:

```bash
kubectl port-forward svc/argocd-server -n argocd 8080:80
```

Open:

```text
http://localhost:8080
```

Get the admin password:

```bash
kubectl -n argocd get secret argocd-initial-admin-secret \
  -o jsonpath='{.data.password}' | base64 -d; echo
```

Login:

```text
Username: admin
Password: command output above
```

ArgoCD applications should be synced and healthy.

Screenshot:

![ArgoCD applications deployed](screenshots/argocd-applications-deployed.png)

---

## 14. Port-forward MLflow, MinIO, PushGateway, and Grafana

Open separate terminal windows for each command.

### MLflow

```bash
kubectl port-forward -n application svc/mlflow 5000:5000
```

Open:

```text
http://localhost:5000
```

### MinIO

```bash
kubectl port-forward -n application svc/minio 9000:9000
```

MinIO API is available at:

```text
http://localhost:9000
```

### PushGateway

```bash
kubectl port-forward -n monitoring svc/pushgateway-prometheus-pushgateway 9091:9091
```

Open:

```text
http://localhost:9091
```

### Grafana

Grafana depends on the monitoring stack name from the previous lesson.

Use one of these commands depending on your namespace and service name:

```bash
kubectl port-forward -n infra-tools svc/prometheus-operator-grafana 3000:80
```

or:

```bash
kubectl port-forward -n monitoring svc/monitoring-grafana 3000:80
```

Open:

```text
http://localhost:3000
```

Default login for the lecture setup:

```text
Username: admin
Password: prom-operator
```

---

## 15. Run `train_and_push.py`

Open a new terminal.

Go to the experiments folder:

```bash
cd experiments
```

Create and activate Python virtual environment:

```bash
python3 -m venv venv
source venv/bin/activate
```

Install dependencies:

```bash
pip install -r requirements.txt
```

Create `.env` file:

```bash
cp .env.example .env
```

Check `.env`:

```bash
cat .env
```

Expected content:

```env
MLFLOW_TRACKING_URI=http://localhost:5000
AWS_ACCESS_KEY_ID=minio
AWS_SECRET_ACCESS_KEY=minio123
MLFLOW_S3_ENDPOINT_URL=http://localhost:9000
PUSHGATEWAY_URL=http://localhost:9091
```

Before running the script, make sure these port-forwards are active in separate terminals:

```bash
kubectl port-forward -n application svc/mlflow 5000:5000
kubectl port-forward -n application svc/minio 9000:9000
kubectl port-forward -n monitoring svc/pushgateway-prometheus-pushgateway 9091:9091
```

Run the experiment script:

```bash
python train_and_push.py
```

The script performs the following actions:

1. Loads the Iris dataset.
2. Trains several `SGDClassifier(log_loss)` models with different:

   * `learning_rate`;
   * `epochs`;
   * `alpha`.
3. Logs parameters, metrics, and artifacts to MLflow.
4. Pushes `mlflow_accuracy` and `mlflow_loss` to PushGateway.
5. Selects the run with the best `accuracy`.
6. Saves the best model locally into:

```text
best_model/model/
best_model/best_run_summary.txt
```

---

## 16. Verify Results in MLflow

Open MLflow:

```text
http://localhost:5000
```

Open the experiment:

```text
Iris Classification PushGateway
```

Check that several runs were created.

Each run should contain:

### Parameters

```text
learning_rate
epochs
alpha
model_type
```

### Metrics

```text
accuracy
loss
```

### Artifacts

```text
model
joblib_model/model.joblib
```

Screenshot:

![MLflow models logged](screenshots/mlflow-models-logged.png)

---

## 17. Verify Artifacts in MinIO

MLflow stores model artifacts in MinIO.

The artifact bucket is:

```text
mlflow-artifacts
```

The screenshot below shows that model artifacts were successfully stored in MinIO:

![MinIO model artifact](screenshots/minio-mode-artefact.png)

---

## 18. Verify Metrics in PushGateway

Open PushGateway:

```text
http://localhost:9091
```

Or check from terminal:

```bash
curl http://localhost:9091/metrics | grep mlflow
```

Expected metrics:

```text
mlflow_accuracy
mlflow_loss
```

Screenshot:

![PushGateway metrics](screenshots/pushgateway-metrics.png)

---

## 19. Verify Prometheus Target

Open Prometheus targets page or check your monitoring UI.

The PushGateway target should be active and healthy.

Screenshot:

![Prometheus targets](screenshots/prometheus-targets.png)

If metrics are visible in PushGateway but not in Grafana, check that Prometheus is scraping PushGateway.

For Prometheus Operator, this is usually done with a `ServiceMonitor`.

Check:

```bash
kubectl get servicemonitor -n monitoring
```

If your Prometheus Operator watches specific labels, make sure the PushGateway ServiceMonitor contains the correct release label, for example:

```yaml
serviceMonitor:
  additionalLabels:
    release: prometheus-operator
```

---

## 20. View Metrics in Grafana

Open Grafana:

```text
http://localhost:3000
```

Go to:

```text
Explore → Prometheus
```

Run query:

```promql
mlflow_accuracy
```

Run query:

```promql
mlflow_loss
```

You can also query only metrics from the experiment job:

```promql
mlflow_accuracy{job="mlflow_experiment"}
```

```promql
mlflow_loss{job="mlflow_experiment"}
```

Screenshot:

![Grafana Explore](screenshots/grafana-explore.png)

---

## 21. Check Local Best Model

After successful script execution, check the generated `best_model` folder:

```bash
ls -la best_model
```

Expected files:

```text
model/
best_run_summary.txt
```

The exact model files inside `best_model/model/` may depend on the MLflow and scikit-learn versions.

---

## 22. Submission Screenshots

The following screenshots are included in the project:

| Screenshot                                     | Description                                  |
| ---------------------------------------------- | -------------------------------------------- |
| `screenshots/argocd-applications-deployed.png` | ArgoCD applications are deployed and healthy |
| `screenshots/mlflow-models-logged.png`         | MLflow experiment runs and logged models     |
| `screenshots/minio-mode-artefact.png`          | MLflow model artifacts stored in MinIO       |
| `screenshots/pushgateway-metrics.png`          | Experiment metrics pushed to PushGateway     |
| `screenshots/prometheus-targets.png`           | Prometheus target for PushGateway            |
| `screenshots/grafana-explore.png`              | Metrics visible in Grafana Explore           |

---

## 23. Expected Final Result

After completing all steps:

```text
MLflow, MinIO, PostgreSQL, and PushGateway are deployed through ArgoCD.
Python script trains several ML models.
Parameters, metrics, and artifacts are logged to MLflow.
Best model is selected automatically.
Best model is copied into best_model/.
Metrics mlflow_accuracy and mlflow_loss are pushed to PushGateway.
Metrics are visible in Grafana Explore.
Screenshots are included in the screenshots/ directory.
```

---

## 24. Safe Destroy Order

To avoid stuck namespaces and ArgoCD finalizer problems, destroy resources in this order.

### Step 1: Destroy ArgoCD applications

```bash
cd terraform/argocd-apps
terraform destroy
```

Check that applications are removed:

```bash
kubectl get applications -n argocd
kubectl get applicationsets -n argocd
```

### Step 2: Destroy ArgoCD itself

```bash
cd ../argocd
terraform destroy
```

### Step 3: Destroy EKS

```bash
cd ../../eks
terraform destroy
```

### Step 4: Destroy VPC

```bash
cd ../vpc
terraform destroy
```

### Step 5: Optional — destroy Terraform state bucket

Only do this if you are sure that all other infrastructure has already been destroyed.

```bash
cd ../state
terraform destroy
```

For homework, it is usually safer to keep the S3 state bucket because the cost is low and it prevents accidental state loss.

---

## 25. Troubleshooting

### MLflow does not open

Check service and pod:

```bash
kubectl get pods -n application
kubectl get svc -n application
```

Restart port-forward:

```bash
kubectl port-forward -n application svc/mlflow 5000:5000
```

Open:

```text
http://localhost:5000
```

### PushGateway metrics are missing

Check if PushGateway is running:

```bash
kubectl get pods -n monitoring
kubectl get svc -n monitoring
```

Check metrics directly:

```bash
curl http://localhost:9091/metrics | grep mlflow
```

If nothing appears, run the script again:

```bash
cd experiments
source venv/bin/activate
python train_and_push.py
```

### Metrics are in PushGateway but not in Grafana

Check Prometheus targets and ServiceMonitor:

```bash
kubectl get servicemonitor -n monitoring
```

Check Prometheus targets page and confirm that PushGateway is being scraped.

### Namespace is stuck in Terminating

This can happen when ArgoCD Applications still have finalizers.

Check applications:

```bash
kubectl get applications -n argocd
```

If needed, delete applications first:

```bash
kubectl delete application <app-name> -n argocd
```

Emergency finalizer removal:

```bash
kubectl patch application <app-name> -n argocd \
  -p '{"metadata":{"finalizers":null}}' \
  --type=merge
```

Use this only if normal deletion does not work.

---

## 26. Short Command Summary

Deploy:

```bash
cd state
terraform init
terraform apply

cd ../vpc
terraform init -backend-config=backend-vpc.hcl
terraform apply

cd ../eks
terraform init -backend-config=backend-eks.hcl
terraform apply

aws eks --region us-east-1 update-kubeconfig \
  --name dz7-eks-cluster \
  --profile goit-terraform

cd ../terraform/argocd
terraform init -backend-config=backend-argocd.hcl
terraform apply

cd ../argocd-apps
terraform init -backend-config=backend-argocd-apps.hcl
terraform apply
```

Run experiment:

```bash
kubectl port-forward -n application svc/mlflow 5000:5000
kubectl port-forward -n application svc/minio 9000:9000
kubectl port-forward -n monitoring svc/pushgateway-prometheus-pushgateway 9091:9091
```

```bash
cd experiments
python3 -m venv venv
source venv/bin/activate
pip install -r requirements.txt
cp .env.example .env
python train_and_push.py
```

Check metrics:

```promql
mlflow_accuracy
mlflow_loss
```

Destroy:

```bash
cd terraform/argocd-apps
terraform destroy

cd ../argocd
terraform destroy

cd ../../eks
terraform destroy

cd ../vpc
terraform destroy
```

Destroy `state/` only if full cleanup is required.
