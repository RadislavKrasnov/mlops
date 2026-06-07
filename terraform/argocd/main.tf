resource "kubernetes_namespace" "argocd" {
  metadata { name = var.argocd_namespace }
}

resource "helm_release" "argocd" {
  name       = "argocd"
  repository = "https://argoproj.github.io/argo-helm"
  chart      = "argo-cd"
  namespace  = kubernetes_namespace.argocd.metadata[0].name

  values = [yamlencode({
    server = { service = { type = "ClusterIP" }, extraArgs = ["--insecure"] }
    configs = {
      cm = { "timeout.reconciliation" = "30s" }
      rbac = {
        "policy.default" = "role:readonly"
        "policy.csv"     = "g, devops, role:admin"
      }
    }
    applicationSet = { enabled = true }
  })]
}
