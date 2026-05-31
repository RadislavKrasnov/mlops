variable "aws_region" {
  description = "AWS region where Lambda functions and Step Function will be created."
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Project prefix used for AWS resource names."
  type        = string
  default     = "mlops-train-automation"
}
