output "argocd_applications" {
  value = [
    "kube-prometheus-stack",
    "loki",
    "promtail",
    "aiops-quality-project",
    "aiops-grafana-dashboard"
  ]
}
