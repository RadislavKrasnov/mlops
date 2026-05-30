output "cluster_name" {
  description = "EKS cluster name."
  value       = module.eks.cluster_name
}

output "cluster_endpoint" {
  description = "Endpoint for the EKS Kubernetes API."
  value       = module.eks.cluster_endpoint
}

output "cluster_arn" {
  description = "EKS cluster ARN."
  value       = module.eks.cluster_arn
}

output "node_group_names" {
  description = "Names of created EKS managed node groups."
  value       = keys(module.eks.eks_managed_node_groups)
}

output "configure_kubectl_command" {
  description = "Command for configuring kubectl access."
  value       = "aws eks --region ${var.aws_region} update-kubeconfig --name ${module.eks.cluster_name} --profile ${var.aws_profile}"
}
