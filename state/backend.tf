# Intentionally local backend for the bootstrap state layer.
# This folder creates the S3 bucket used by vpc/, eks/ and optionally root.
# Keep it separate so you can destroy the EKS/VPC infrastructure without deleting the state bucket first.
