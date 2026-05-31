terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

locals {
  lambda_dir = "${path.module}/lambda"
}

resource "aws_iam_role" "lambda_exec" {
  name = "${var.project_name}-lambda-exec-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = "sts:AssumeRole"
        Principal = {
          Service = "lambda.amazonaws.com"
        }
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "lambda_basic_execution" {
  role       = aws_iam_role.lambda_exec.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}


resource "aws_lambda_function" "validate" {
  function_name    = "${var.project_name}-validate-data"
  role             = aws_iam_role.lambda_exec.arn
  handler          = "validate.handler"
  runtime          = "python3.10"
  filename         = "${local.lambda_dir}/validate.zip"
  source_code_hash = filebase64sha256("${local.lambda_dir}/validate.zip")

  timeout = 30
}

resource "aws_lambda_function" "log_metrics" {
  function_name    = "${var.project_name}-log-metrics"
  role             = aws_iam_role.lambda_exec.arn
  handler          = "log_metrics.handler"
  runtime          = "python3.10"
  filename         = "${local.lambda_dir}/log_metrics.zip"
  source_code_hash = filebase64sha256("${local.lambda_dir}/log_metrics.zip")

  timeout = 30
}

resource "aws_iam_role" "stepfunction_exec" {
  name = "${var.project_name}-stepfunction-exec-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = "sts:AssumeRole"
        Principal = {
          Service = "states.amazonaws.com"
        }
      }
    ]
  })
}

resource "aws_iam_role_policy" "stepfunction_invoke_lambda" {
  name = "${var.project_name}-invoke-lambda-policy"
  role = aws_iam_role.stepfunction_exec.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "lambda:InvokeFunction"
        ]
        Resource = [
          aws_lambda_function.validate.arn,
          aws_lambda_function.log_metrics.arn
        ]
      }
    ]
  })
}

resource "aws_sfn_state_machine" "mlops_training_pipeline" {
  name     = "${var.project_name}-pipeline"
  role_arn = aws_iam_role.stepfunction_exec.arn
  type     = "STANDARD"

  definition = jsonencode({
    Comment = "Automated MLOps training pipeline: validate data and log metrics"
    StartAt = "ValidateData"
    States = {
      ValidateData = {
        Type       = "Task"
        Resource   = aws_lambda_function.validate.arn
        ResultPath = "$.validation"
        Next       = "LogMetrics"
        Retry = [
          {
            ErrorEquals     = ["States.TaskFailed"]
            IntervalSeconds = 2
            MaxAttempts     = 2
            BackoffRate     = 2.0
          }
        ]
      }
      LogMetrics = {
        Type       = "Task"
        Resource   = aws_lambda_function.log_metrics.arn
        ResultPath = "$.metrics_logging"
        End        = true
        Retry = [
          {
            ErrorEquals     = ["States.TaskFailed"]
            IntervalSeconds = 2
            MaxAttempts     = 2
            BackoffRate     = 2.0
          }
        ]
      }
    }
  })

  depends_on = [aws_iam_role_policy.stepfunction_invoke_lambda]
}

output "state_machine_arn" {
  description = "ARN of the created AWS Step Function. Add this value to GitLab CI variable AWS_STEP_FUNCTION_ARN."
  value       = aws_sfn_state_machine.mlops_training_pipeline.arn
}

output "validate_lambda_name" {
  description = "Validate Lambda function name."
  value       = aws_lambda_function.validate.function_name
}

output "log_metrics_lambda_name" {
  description = "Log metrics Lambda function name."
  value       = aws_lambda_function.log_metrics.function_name
}
