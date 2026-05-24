output "argocd_namespace" {
  description = "Namespace where ArgoCD is installed."
  value       = var.argocd_namespace
}

output "argocd_ui_port_forward_command" {
  description = "Command to open ArgoCD UI locally."
  value       = "kubectl port-forward svc/argocd-server -n ${var.argocd_namespace} 8080:80"
}

output "argocd_initial_admin_password_command" {
  description = "Command to get initial admin password."
  value       = "kubectl -n ${var.argocd_namespace} get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d; echo"
}

output "watched_git_repo" {
  description = "Git repository watched by ApplicationSet."
  value       = var.app_repo_url
}
