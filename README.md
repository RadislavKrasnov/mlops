# Automated ML Training with GitLab CI and AWS Step Functions

This project implements a minimal automated ML training workflow using **AWS Step Functions**, **AWS Lambda**, **Terraform**, and **GitLab CI/CD**.

The purpose of the task is to demonstrate how a model training pipeline can be triggered automatically from GitLab CI and orchestrated in AWS as a controlled, repeatable workflow.

The implemented workflow contains two simplified pipeline steps:

1. **ValidateData** — validates or simulates validation of input data.
2. **LogMetrics** — logs or simulates logging of training metrics.

In a real production MLOps system, these steps could be extended with dataset validation, preprocessing, SageMaker training jobs, MLflow metric tracking, Model Registry updates, and notifications.

---

## Project Structure

```text
mlops-train-automation/
├── terraform/
│   ├── main.tf
│   ├── variables.tf
│   └── lambda/
│       ├── validate.py
│       ├── log_metrics.py
│       ├── validate.zip
│       └── log_metrics.zip
├── screenshots/
│   ├── gitlab-job-log.png
│   ├── gitlab-pipeline-details.png
│   ├── gitlab-pipelines.png
│   ├── step-functions-graph.png
│   └── step-functions-input-output.png
├── .gitlab-ci.yml
└── README.md
```

---

## Architecture Overview

The automation flow is:

```text
GitLab push
   ↓
GitLab CI train-model job
   ↓
AWS CLI command: aws stepfunctions start-execution
   ↓
AWS Step Functions state machine
   ↓
ValidateData Lambda
   ↓
LogMetrics Lambda
```

GitLab CI is responsible for triggering the workflow after a push event. AWS Step Functions is responsible for orchestrating the pipeline steps. AWS Lambda functions represent individual stages of the training automation process.

---

## 1. Lambda Functions

The Lambda functions are located in:

```text
terraform/lambda/
```

### `validate.py`

This function represents the data validation step. In this homework implementation, it contains simple mock logic and prints validation information.

Example purpose in a real project:

- validate input JSON;
- check dataset path;
- check required CSV columns;
- verify data schema;
- stop the pipeline if input data is invalid.

### `log_metrics.py`

This function represents the metric logging step. In this homework implementation, it contains simple mock logic and prints logging information.

Example purpose in a real project:

- log accuracy, loss, precision, recall;
- send metrics to MLflow;
- update a model registry;
- send status information to monitoring tools.

---

## 2. How to Build Lambda ZIP Archives

AWS Lambda functions are deployed from `.zip` archives. The archives are stored in the same folder as the Python Lambda files.

Go to the Lambda directory:

```bash
cd terraform/lambda
```

Create ZIP archives:

```bash
zip validate.zip validate.py
zip log_metrics.zip log_metrics.py
```

Check that the archives were created:

```bash
ls -la
```

Expected files:

```text
validate.py
log_metrics.py
validate.zip
log_metrics.zip
```

Return to the Terraform directory:

```bash
cd ..
```

---

## 3. Terraform Infrastructure

Terraform is used to create all required AWS resources.

The main Terraform configuration is located in:

```text
terraform/main.tf
```

It creates:

- IAM role for Lambda execution;
- IAM policy for Lambda CloudWatch logging;
- `ValidateData` Lambda function;
- `LogMetrics` Lambda function;
- IAM role for AWS Step Functions;
- IAM policy that allows Step Functions to invoke Lambda functions;
- AWS Step Functions state machine.

The Step Function contains two sequential states:

```text
ValidateData → LogMetrics
```

---

## 4. How to Deploy Infrastructure with Terraform

Go to the Terraform directory:

```bash
cd terraform
```

Initialize Terraform:

```bash
terraform init
```

Preview the planned infrastructure changes:

```bash
terraform plan
```

Apply the configuration:

```bash
terraform apply
```

When Terraform asks for confirmation, type:

```text
yes
```

After successful deployment, Terraform outputs the Step Function ARN. Example:

```text
state_machine_arn = "arn:aws:states:us-east-1:123456789012:stateMachine:mlops-train-automation-pipeline"
```

This ARN is required for the GitLab CI/CD variable `AWS_STEP_FUNCTION_ARN`.

---

## 5. How to Manually Start the Step Function

After Terraform deployment, the Step Function can be started manually using AWS CLI.

Replace the ARN with your real Step Function ARN:

```bash
aws stepfunctions start-execution \
  --region "us-east-1" \
  --state-machine-arn "arn:aws:states:us-east-1:123456789012:stateMachine:mlops-train-automation-pipeline" \
  --name "manual-test-$(date +%s)" \
  --input '{"source":"manual", "commit":"local-test", "branch":"lesson-10"}'
```

Expected result:

```json
{
  "executionArn": "arn:aws:states:us-east-1:123456789012:execution:mlops-train-automation-pipeline:manual-test-...",
  "startDate": "2026-05-31T..."
}
```

---

## 6. How to Verify the Step Function in AWS Console

Open AWS Console and go to:

```text
AWS Console → Step Functions → State machines
```

Open the created state machine and check the execution graph.

The workflow should contain two successful steps:

```text
ValidateData
LogMetrics
```

Screenshot evidence:

![Step Functions graph](screenshots/step-functions-graph.png)

You can also open the execution details and check the input and output data.

Screenshot evidence:

![Step Functions input and output](screenshots/step-functions-input-output.png)

---

## 7. GitLab CI/CD Integration

The project contains a `.gitlab-ci.yml` file that starts the AWS Step Function automatically after a push event.

The GitLab CI job is called:

```text
train-model
```

It uses the official AWS CLI Docker image:

```yaml
image:
  name: amazon/aws-cli:2.15.0
  entrypoint: [""]
```

The job runs the following command:

```bash
aws stepfunctions start-execution \
  --region "$AWS_DEFAULT_REGION" \
  --state-machine-arn "$AWS_STEP_FUNCTION_ARN" \
  --name "train-${CI_COMMIT_SHORT_SHA}-$(date +%s)" \
  --input "{\"source\":\"gitlab-ci\", \"commit\":\"${CI_COMMIT_SHORT_SHA}\", \"branch\":\"${CI_COMMIT_REF_NAME}\"}"
```

This command starts a new Step Function execution and passes GitLab metadata as JSON input.

---

## 8. Required GitLab CI/CD Variables

The following variables must be added in GitLab:

```text
Settings → CI/CD → Variables
```

Required variables:

| Variable | Description | Example |
|---|---|---|
| `AWS_ACCESS_KEY_ID` | AWS access key used by GitLab CI | `AKIA...` |
| `AWS_SECRET_ACCESS_KEY` | AWS secret key used by GitLab CI | `********` |
| `AWS_DEFAULT_REGION` | AWS region where the Step Function is deployed | `us-east-1` |
| `AWS_STEP_FUNCTION_ARN` | ARN of the deployed Step Function | `arn:aws:states:us-east-1:123456789012:stateMachine:mlops-train-automation-pipeline` |

Important notes:

- `AWS_ACCESS_KEY_ID` and `AWS_SECRET_ACCESS_KEY` should be masked.
- If the branch `lesson-10` is not protected, the variables should not be marked as protected.
- If protected variables are used, the `lesson-10` branch must also be protected.

---

## 9. Example JSON Passed from GitLab CI

The GitLab CI job passes the following JSON structure to AWS Step Functions:

```json
{
  "source": "gitlab-ci",
  "commit": "14a2143",
  "branch": "lesson-10"
}
```

Explanation:

| Field | Meaning |
|---|---|
| `source` | Shows that the execution was started from GitLab CI |
| `commit` | Short Git commit SHA from GitLab |
| `branch` | Git branch that triggered the pipeline |

This input is available inside the Step Function execution and can be passed between pipeline steps.

---

## 10. GitLab Pipeline Verification

After pushing changes to the `lesson-10` branch, GitLab starts the pipeline automatically.

Screenshot evidence of pipelines:

![GitLab pipelines](screenshots/gitlab-pipelines.png)

Pipeline details:

![GitLab pipeline details](screenshots/gitlab-pipeline-details.png)

The `train-model` job log shows that the AWS CLI command was executed successfully and that Step Functions execution was started.

Screenshot evidence:

![GitLab job log](screenshots/gitlab-job-log.png)

---

## 11. Full Execution Flow

1. A developer pushes code to the `lesson-10` branch.
2. GitLab CI starts the `train-model` job.
3. The job uses the `amazon/aws-cli:2.15.0` Docker image.
4. GitLab CI reads AWS credentials and Step Function ARN from CI/CD variables.
5. The job executes `aws stepfunctions start-execution`.
6. AWS Step Functions starts a new execution.
7. Step Functions invokes the `ValidateData` Lambda function.
8. After successful validation, Step Functions invokes the `LogMetrics` Lambda function.
9. The execution finishes successfully.
10. The result can be checked in AWS Step Functions Console and GitLab CI logs.

---

## 12. Useful Commands Summary

Build Lambda archives:

```bash
cd terraform/lambda
zip validate.zip validate.py
zip log_metrics.zip log_metrics.py
cd ..
```

Deploy infrastructure:

```bash
cd terraform
terraform init
terraform plan
terraform apply
```

Get Step Function ARN:

```bash
terraform output state_machine_arn
```

Manually start Step Function:

```bash
aws stepfunctions start-execution \
  --region "us-east-1" \
  --state-machine-arn "YOUR_STEP_FUNCTION_ARN" \
  --name "manual-test-$(date +%s)" \
  --input '{"source":"manual", "commit":"local-test", "branch":"lesson-10"}'
```

Push to GitLab branch:

```bash
git add .
git commit -m "Add automated ML training pipeline with Step Functions"
git push origin lesson-10
```

---
