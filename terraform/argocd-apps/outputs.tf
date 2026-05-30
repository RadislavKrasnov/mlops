output "argocd_namespace" {
  description = "Namespace where ArgoCD ApplicationSet is created."
  value       = var.argocd_namespace
}

output "watched_git_repo" {
  description = "Git repository watched by ApplicationSet."
  value       = var.app_repo_url
}

output "namespaces_appset_name" {
  description = "ApplicationSet created by this layer."
  value       = kubernetes_manifest.namespaces_appset.manifest.metadata.name
}
