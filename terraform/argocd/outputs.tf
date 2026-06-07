output "argocd_namespace" { value = var.argocd_namespace }
output "port_forward_command" { value = "kubectl port-forward svc/argocd-server -n ${var.argocd_namespace} 8080:443" }
