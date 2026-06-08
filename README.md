# Final project

This project implements a cloud-based AIOps / MLOps quality monitoring system for a machine learning inference service.

The system runs on **AWS EKS** and follows such architecture:

- Terraform is used for AWS infrastructure.
- ArgoCD is used for GitOps deployment.
- FastAPI serves the ML model as an inference API.
- Alibi Detect checks input data drift.
- Prometheus and Grafana collect and visualize metrics.
- Loki and Promtail collect application logs.
- GitLab CI retrains the model, builds a new Docker image, updates the Helm chart, and lets ArgoCD redeploy the new version.

The project demonstrates the full lifecycle:

```text
request → prediction → logging → drift detection → metrics → retrain pipeline → new image → GitOps redeploy
```

---

## 1. Project structure

```text
aiops-quality-project/
├── app/
│   ├── main.py                 # FastAPI inference service
│   └── requirements.txt
├── model/
│   ├── train.py                # Retrain script
│   ├── requirements.txt
│   ├── model.pkl               # Trained model artifact
│   ├── reference_data.npy      # Reference data for Alibi Detect
│   ├── reference_stats.json
│   └── drift_detector/         # Saved Alibi Detect KSDrift detector
├── helm/
│   ├── Chart.yaml
│   ├── values.yaml
│   └── templates/
│       ├── deployment.yaml
│       ├── service.yaml
│       └── servicemonitor.yaml
├── argocd/
│   └── application.yaml
├── terraform/
│   ├── state/                  # S3 backend bootstrap
│   ├── ecr/                    # AWS ECR repository
│   ├── vpc/                    # AWS VPC
│   ├── eks/                    # AWS EKS cluster
│   ├── argocd/                 # ArgoCD installation
│   └── argocd-apps/            # ArgoCD Applications
├── prometheus/
│   └── additionalScrapeConfigs.yaml
├── grafana/
│   ├── dashboards.json
│   └── manifests/
│       └── dashboard-configmap.yaml
├── loki/
│   └── promtail-values.yaml
├── sreenshots/
│   ├── ArgoCD.png
│   ├── Drift-detection-Logs-Metrics.png
│   ├── FastAPI-prediction.png
│   ├── GitLab-CI.png
│   ├── Grafana.png
│   └── Kubernetes-pods.png
├── Dockerfile
├── .gitlab-ci.yml
└── README.md
```

---

## 2. Infrastructure overview

The project is deployed to AWS and Kubernetes using separated infrastructure layers.

### 2.1 Terraform infrastructure

Terraform creates the cloud infrastructure:

| Terraform folder | Purpose |
|---|---|
| `terraform/state` | Creates the S3 bucket used as remote Terraform state storage |
| `terraform/ecr` | Creates AWS ECR repository for the inference Docker image |
| `terraform/vpc` | Creates AWS VPC, subnets, routing, NAT Gateway and Kubernetes subnet tags |
| `terraform/eks` | Creates AWS EKS cluster and worker nodes |
| `terraform/argocd` | Installs ArgoCD into the EKS cluster |
| `terraform/argocd-apps` | Creates ArgoCD Applications for all Kubernetes apps |

### 2.2 Kubernetes and GitOps layer

ArgoCD manages all application-level Kubernetes resources:

| ArgoCD Application | Purpose |
|---|---|
| `aiops-quality-project` | FastAPI inference service |
| `kube-prometheus-stack` | Prometheus, Grafana, Alertmanager and exporters |
| `loki` | Log storage |
| `promtail` | Log collector for Kubernetes pod stdout |
| `aiops-grafana-dashboard` | Grafana dashboard ConfigMap |

### 2.3 Runtime flow

```text
Client request
  ↓
FastAPI /predict
  ↓
Model prediction
  ↓
Alibi Detect KSDrift check
  ↓
Logs written to stdout
  ↓
Promtail sends logs to Loki
  ↓
Prometheus scrapes /metrics
  ↓
Grafana shows requests, latency and drift alerts
  ↓
If drift is detected, FastAPI triggers GitLab CI retrain pipeline
  ↓
GitLab CI retrains model, builds image, updates Helm chart
  ↓
ArgoCD syncs and deploys the new model service version
```

---

## 3. Main components

### 3.1 FastAPI inference service

The FastAPI service is implemented in:

```text
app/main.py
```

Main endpoints:

| Endpoint | Method | Purpose |
|---|---|---|
| `/health` | `GET` | Health check used by Kubernetes probes |
| `/predict` | `POST` | Runs model prediction and drift detection |
| `/metrics` | `GET` | Exposes Prometheus metrics |

The model is loaded during application startup from:

```text
/models/model.pkl
```

The main inference logic uses a separate function:

```python
def predict(data: np.ndarray) -> List[Any]:
    predictions = model.predict(data)
    return predictions.tolist()
```

### 3.2 Drift detection

Drift detection is implemented with **Alibi Detect KSDrift**.

The detector is created during training in:

```text
model/train.py
```

The generated artifacts are:

```text
model/reference_data.npy
model/drift_detector/
```

During inference, FastAPI checks each input batch with Alibi Detect. If drift is detected:

- a warning is written to logs;
- Prometheus counter `drift_detected_total` is incremented;
- GitLab CI retrain webhook is triggered if configured.

Example drift log:

```text
Drift detected: alibi_ksdrift p_val_threshold=0.05 min_p_value=0.0 max_distance=1.0
```

### 3.3 Monitoring

Prometheus scrapes the FastAPI service metrics from:

```text
/metrics
```

Important metrics:

| Metric | Meaning |
|---|---|
| `inference_requests_total` | Total HTTP requests |
| `inference_latency_seconds` | Request latency |
| `model_predictions_total` | Total predictions returned |
| `drift_detected_total` | Total drift detections |

### 3.4 Logging

The FastAPI application logs input data, predictions and drift events to stdout.

Promtail collects pod stdout logs and sends them to Loki.

Grafana can query logs from Loki using LogQL.

Example useful LogQL queries:

```logql
{namespace="application"}
```

```logql
{namespace="application"} |= "Drift detected"
```

```logql
{namespace="application"} |= "inference_input"
```

### 3.5 GitLab CI retrain pipeline

The GitLab CI pipeline is defined in:

```text
.gitlab-ci.yml
```

It contains the following stages:

```text
retrain-model → build-image → update-helm-chart
```

| Job | Purpose |
|---|---|
| `retrain-model` | Runs `model/train.py` and generates new model artifacts |
| `build-image` | Builds and pushes a Docker image to AWS ECR |
| `update-helm-chart` | Updates the image tag in `helm/values.yaml` and pushes it to GitLab |

ArgoCD detects the Helm chart change and redeploys the FastAPI service.

---

## 4. Prerequisites

Install these tools on your local machine:

```text
aws cli
terraform
kubectl
git
curl
jq
unzip
```

You do **not** need local Kubernetes, Minikube or Docker Desktop Kubernetes. All Kubernetes workloads run in AWS EKS.

Configure AWS profile:

```bash
aws configure --profile goit-terraform
```

Export environment variables:

```bash
export AWS_PROFILE=goit-terraform
export AWS_DEFAULT_REGION=us-east-1
export AWS_REGION=us-east-1

export AWS_ACCOUNT_ID=$(aws sts get-caller-identity   --profile goit-terraform   --query Account   --output text)
```

Check AWS access:

```bash
aws sts get-caller-identity --profile goit-terraform
```

---

## 5. How to run the project

### 5.1 Push project to GitLab

Create a GitLab repository and push the project to the `final-project` branch:

```bash
git init
git checkout -b final-project
git add .
git commit -m "Initial final project"
git remote add origin https://gitlab.com/<your-username>/aiops-quality-project.git
git push -u origin final-project
```

### 5.2 Configure ECR repository URL

Replace the ECR placeholder in `helm/values.yaml`:

```bash
export ECR_REPO_URL="$AWS_ACCOUNT_ID.dkr.ecr.$AWS_DEFAULT_REGION.amazonaws.com/aiops-quality-project"

sed -i "s|<account_id>.dkr.ecr.us-east-1.amazonaws.com/aiops-quality-project|$ECR_REPO_URL|g" helm/values.yaml
```

Commit and push:

```bash
git add helm/values.yaml
git commit -m "Configure ECR repository"
git push origin final-project
```

### 5.3 Create Terraform state bucket

```bash
cd terraform/state
terraform init
terraform apply -auto-approve
```

### 5.4 Create ECR repository

```bash
cd ../ecr
terraform init
terraform apply -auto-approve
```

### 5.5 Create VPC

```bash
cd ../vpc
terraform init
terraform apply -auto-approve
```

### 5.6 Create EKS cluster

```bash
cd ../eks
terraform init
terraform apply -auto-approve
```

Configure local `kubectl` access to AWS EKS:

```bash
aws eks update-kubeconfig   --region us-east-1   --name aiops-quality-eks   --profile goit-terraform
```

Check cluster nodes:

```bash
kubectl get nodes
```

### 5.7 Install ArgoCD

```bash
cd ../argocd
terraform init
terraform apply -auto-approve
```

Check ArgoCD pods:

```bash
kubectl get pods -n infra-tools
```

Open ArgoCD UI:

```bash
kubectl port-forward svc/argocd-server -n infra-tools 8080:443
```

Open:

```text
https://localhost:8080
```

Get ArgoCD admin password:

```bash
kubectl get secret argocd-initial-admin-secret   -n infra-tools   -o jsonpath="{.data.password}" | base64 -d && echo
```

### 5.8 Configure GitLab CI/CD variables

In GitLab:

```text
Project → Settings → CI/CD → Variables
```

Add:

| Variable | Value |
|---|---|
| `AWS_ACCESS_KEY_ID` | AWS access key |
| `AWS_SECRET_ACCESS_KEY` | AWS secret key |
| `AWS_DEFAULT_REGION` | `us-east-1` |
| `AWS_ACCOUNT_ID` | AWS account ID |
| `GITLAB_TOKEN` | GitLab token with `api`, `read_repository`, `write_repository` permissions |

### 5.9 Run the first GitLab CI pipeline

Run pipeline from GitLab UI:

```text
Build → Pipelines → Run pipeline
Branch: final-project
```

Expected jobs:

```text
retrain-model
build-image
update-helm-chart
```

After the pipeline finishes, pull changes locally:

```bash
git pull origin final-project
```

The pipeline should update the Docker image tag in:

```text
helm/values.yaml
```

### 5.10 Create ArgoCD Applications

If the GitLab repository requires authentication, create a GitLab Deploy Token with `read_repository` permission and pass it to Terraform.

```bash
cd terraform/argocd-apps

terraform init

terraform apply   -var="repo_url=https://gitlab.com/<your-username>/aiops-quality-project.git"   -var="target_revision=final-project"   -var="git_username=<GITLAB_DEPLOY_TOKEN_USERNAME>"   -var="git_token=<GITLAB_DEPLOY_TOKEN_VALUE>"   -auto-approve
```

If your repository is public and ArgoCD can read it without credentials, the token variables can be omitted:

```bash
terraform apply   -var="repo_url=https://gitlab.com/<your-username>/aiops-quality-project.git"   -var="target_revision=final-project"   -auto-approve
```

Check ArgoCD apps:

```bash
kubectl get applications -n infra-tools
```

Expected:

```text
aiops-grafana-dashboard
aiops-quality-project
kube-prometheus-stack
loki
promtail
```

Check Kubernetes pods:

```bash
kubectl get pods -n application
kubectl get pods -n monitoring
kubectl get pods -n logging
```

![Grafana screenshot](sreenshots/Kubernetes-pods.png)

---

## 6. How to test an inference request

Port-forward the FastAPI service:

```bash
kubectl port-forward svc/aiops-quality-api -n application 8081:80
```

Health check:

```bash
curl http://localhost:8081/health
```

Expected response:

```json
{
  "status": "ok",
  "model_loaded": true,
  "drift_enabled": true
}
```

Send normal prediction request:

```bash
curl -X POST http://localhost:8081/predict   -H "Content-Type: application/json"   -d '{"features":[5.1,3.5,1.4,0.2]}'
```

Expected response format:

```json
{
  "predictions": [0],
  "drift_detected": false,
  "drift_reason": null,
  "model_path": "/models/model.pkl"
}
```

Evidence screenshot:

![FastAPI prediction screenshot](sreenshots/FastAPI-prediction.png)

---

## 7. How to check logging

The application logs each request input and output to stdout.

Check logs directly with Kubernetes:

```bash
kubectl logs -n application deploy/aiops-quality-api --tail=100
```

Expected log examples:

```text
inference_input=[[5.1, 3.5, 1.4, 0.2]]
inference_output=[0] drift_detected=False
```

Logs are collected by Promtail and sent to Loki.

To check logs in Grafana:

1. Open Grafana.
2. Go to **Explore**.
3. Select Loki data source.
4. Run a query:

```logql
{namespace="application"}
```

To search for inference logs:

```logql
{namespace="application"} |= "inference_input"
```

Evidence screenshot:

![Drift detection, logs and metrics screenshot](sreenshots/Drift-detection-Logs-Metrics.png)

---

## 8. How to check drift detector

Send abnormal input:

```bash
curl -X POST http://localhost:8081/predict   -H "Content-Type: application/json"   -d '{"features":[100,100,100,100]}'
```

Expected response format:

```json
{
  "predictions": [2],
  "drift_detected": true,
  "drift_reason": "alibi_ksdrift p_val_threshold=0.05 min_p_value=0.0 max_distance=1.0",
  "model_path": "/models/model.pkl"
}
```

Check logs:

```bash
kubectl logs -n application deploy/aiops-quality-api --tail=100
```

Expected log:

```text
Drift detected: alibi_ksdrift p_val_threshold=0.05 min_p_value=0.0 max_distance=1.0
```

Check Prometheus metric directly:

```bash
curl http://localhost:8081/metrics | grep drift
```

Expected metric:

```text
drift_detected_total{reason="alibi_ksdrift"} 1.0
```

In Grafana, the dashboard shows:

- request count;
- latency;
- drift detections.

Evidence screenshots:

![Drift detection, logs and metrics screenshot](sreenshots/Drift-detection-Logs-Metrics.png)
![Grafana screenshot](sreenshots/Grafana.png)

---

## 9. How to configure secure GitLab retrain webhook

The GitLab trigger token must **not** be stored in `helm/values.yaml`.

Instead, it is stored as a Kubernetes Secret.

### 9.1 Create GitLab pipeline trigger token

In GitLab:

```text
Project → Settings → CI/CD → Pipeline trigger tokens
```

Create a trigger token.

Find project ID:

```text
Project → Settings → General → Project ID
```

Webhook URL format:

```text
https://gitlab.com/api/v4/projects/<PROJECT_ID>/trigger/pipeline
```

### 9.2 Create Kubernetes Secret

```bash
kubectl create secret generic gitlab-retrain-webhook-secret   -n application   --from-literal=GITLAB_RETRAIN_WEBHOOK_URL="https://gitlab.com/api/v4/projects/<PROJECT_ID>/trigger/pipeline"   --from-literal=GITLAB_TRIGGER_TOKEN="<YOUR_TRIGGER_TOKEN>"   --dry-run=client -o yaml | kubectl apply -f -
```

Restart the deployment:

```bash
kubectl rollout restart deployment/aiops-quality-api -n application
kubectl rollout status deployment/aiops-quality-api -n application
```

Verify that the deployment reads values from the Secret:

```bash
kubectl describe deployment aiops-quality-api -n application
```

Expected:

```text
GITLAB_RETRAIN_WEBHOOK_URL: <set to the key 'GITLAB_RETRAIN_WEBHOOK_URL' in secret 'gitlab-retrain-webhook-secret'>
GITLAB_TRIGGER_TOKEN:       <set to the key 'GITLAB_TRIGGER_TOKEN' in secret 'gitlab-retrain-webhook-secret'>
```

Do not commit the trigger token to Git.

---

## 10. How to verify retrain pipeline works

After the Secret is configured, send drift input again:

```bash
curl -X POST http://localhost:8081/predict   -H "Content-Type: application/json"   -d '{"features":[100,100,100,100]}'
```

Check logs:

```bash
kubectl logs -n application deploy/aiops-quality-api --tail=100
```

Expected log:

```text
Drift detected: alibi_ksdrift ...
Retrain webhook status=201 body=...
```

Then open GitLab:

```text
Build → Pipelines
```

A new pipeline should be triggered.

Expected pipeline jobs:

```text
retrain-model
build-image
update-helm-chart
```

Evidence screenshot:

![GitLab CI screenshot](sreenshots/GitLab-CI.png)

---

## 11. How to update the model

There are two ways to update the model.

### 11.1 Automatic update through drift-triggered retrain

1. Drift is detected by Alibi Detect.
2. FastAPI triggers GitLab CI.
3. GitLab CI runs `model/train.py`.
4. A new `model.pkl`, `reference_data.npy`, and `drift_detector/` are generated.
5. GitLab CI builds a new Docker image.
6. The image is pushed to AWS ECR.
7. GitLab CI updates `helm/values.yaml` with the new image tag.
8. ArgoCD detects the Git change.
9. ArgoCD redeploys the FastAPI service with the new model image.

Check rollout:

```bash
kubectl rollout status deployment/aiops-quality-api -n application
```

Check the deployed image:

```bash
kubectl get deployment aiops-quality-api -n application   -o jsonpath='{.spec.template.spec.containers[0].image}' && echo
```

### 11.2 Manual update through GitLab CI

Run a pipeline manually:

```text
GitLab → Build → Pipelines → Run pipeline
Branch: final-project
```

After the pipeline finishes:

```bash
git pull origin final-project
kubectl rollout status deployment/aiops-quality-api -n application
```

---

## 12. How to check monitoring in Grafana

Port-forward Grafana:

```bash
kubectl port-forward svc/kube-prometheus-stack-grafana -n monitoring 3000:80
```

Open:

```text
http://localhost:3000
```

Default credentials:

```text
Username: admin
Password: prom-operator
```

The dashboard is installed from:

```text
grafana/manifests/dashboard-configmap.yaml
```

It shows:

- inference requests;
- request latency;
- model predictions;
- drift detections.

Evidence screenshot:

![Grafana screenshot](sreenshots/Grafana.png)

---

## 13. Cleanup after finishing the task

To avoid future AWS charges, destroy all cloud resources after the task is checked and screenshots are saved.

Recommended order:

```bash
cd terraform/argocd-apps
terraform destroy -auto-approve

cd ../argocd
terraform destroy -auto-approve

cd ../eks
terraform destroy -auto-approve

cd ../vpc
terraform destroy -auto-approve
```

Before destroying ECR, delete repository images:

```bash
aws ecr batch-delete-image   --repository-name aiops-quality-project   --region us-east-1   --profile goit-terraform   --image-ids "$(aws ecr list-images     --repository-name aiops-quality-project     --region us-east-1     --profile goit-terraform     --query 'imageIds'     --output json)"
```

Then destroy ECR:

```bash
cd ../ecr
terraform destroy -auto-approve
```

Empty the Terraform state bucket before destroying it:

```bash
aws s3 rm s3://mlops-terraform-goit-aiops-quality   --recursive   --profile goit-terraform
```

Because versioning is enabled, also delete object versions and delete markers if needed.

Then destroy the state bucket:

```bash
cd ../state
terraform destroy -auto-approve
```
