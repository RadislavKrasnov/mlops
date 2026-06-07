locals {
  common_sync_policy = {
    automated = {
      prune    = true
      selfHeal = true
    }
    syncOptions = ["CreateNamespace=true", "ServerSideApply=true"]
  }
}

resource "kubernetes_manifest" "kube_prometheus_stack" {
  manifest = {
    apiVersion = "argoproj.io/v1alpha1"
    kind       = "Application"
    metadata = {
      name      = "kube-prometheus-stack"
      namespace = var.argocd_namespace
    }
    spec = {
      project = "default"
      source = {
        repoURL        = "https://prometheus-community.github.io/helm-charts"
        chart          = "kube-prometheus-stack"
        targetRevision = var.kube_prometheus_stack_version
        helm = {
          values = yamlencode({
            grafana = {
              adminPassword = "prom-operator"
              sidecar = {
                dashboards = {
                  enabled         = true
                  label           = "grafana_dashboard"
                  searchNamespace = "ALL"
                }
              }
            }
            prometheus = {
              prometheusSpec = {
                serviceMonitorSelectorNilUsesHelmValues = false
                podMonitorSelectorNilUsesHelmValues     = false
              }
            }
          })
        }
      }
      destination = {
        server    = "https://kubernetes.default.svc"
        namespace = "monitoring"
      }
      syncPolicy = local.common_sync_policy
    }
  }
}

resource "kubernetes_manifest" "loki" {
  manifest = {
    apiVersion = "argoproj.io/v1alpha1"
    kind       = "Application"
    metadata = {
      name      = "loki"
      namespace = var.argocd_namespace
    }
    spec = {
      project = "default"
      source = {
        repoURL        = "https://grafana.github.io/helm-charts"
        chart          = "loki"
        targetRevision = var.loki_chart_version
        helm = {
          values = yamlencode({
            deploymentMode = "SingleBinary"
            loki = {
              auth_enabled = false
              commonConfig = { replication_factor = 1 }
              storage      = { type = "filesystem" }
              schemaConfig = {
                configs = [{
                  from         = "2024-04-01"
                  store        = "tsdb"
                  object_store = "filesystem"
                  schema       = "v13"
                  index = {
                    prefix = "loki_index_"
                    period = "24h"
                  }
                }]
              }
            }
            singleBinary = {
              replicas = 1
              persistence = { enabled = false }
            }
            test        = { enabled = false }
            lokiCanary  = { enabled = false }
            gateway     = { enabled = true }
          })
        }
      }
      destination = {
        server    = "https://kubernetes.default.svc"
        namespace = "logging"
      }
      syncPolicy = local.common_sync_policy
    }
  }
}

resource "kubernetes_manifest" "promtail" {
  manifest = {
    apiVersion = "argoproj.io/v1alpha1"
    kind       = "Application"
    metadata = {
      name      = "promtail"
      namespace = var.argocd_namespace
    }
    spec = {
      project = "default"
      source = {
        repoURL        = "https://grafana.github.io/helm-charts"
        chart          = "promtail"
        targetRevision = var.promtail_chart_version
        helm = {
          values = yamlencode({
            config = {
              clients = [{ url = "http://loki-gateway.logging.svc.cluster.local/loki/api/v1/push" }]
              snippets = {
                pipelineStages = [{ cri = {} }]
                extraRelabelConfigs = [{
                  source_labels = ["__meta_kubernetes_pod_label_logging"]
                  regex         = "promtail"
                  action        = "keep"
                }]
              }
            }
          })
        }
      }
      destination = {
        server    = "https://kubernetes.default.svc"
        namespace = "logging"
      }
      syncPolicy = local.common_sync_policy
    }
  }

  depends_on = [kubernetes_manifest.loki]
}

resource "kubernetes_manifest" "aiops_quality_application" {
  manifest = {
    apiVersion = "argoproj.io/v1alpha1"
    kind       = "Application"
    metadata = {
      name      = "aiops-quality-project"
      namespace = var.argocd_namespace
    }
    spec = {
      project = "default"
      source = {
        repoURL        = var.repo_url
        targetRevision = var.target_revision
        path           = "helm"
        helm           = { valueFiles = ["values.yaml"] }
      }
      destination = {
        server    = "https://kubernetes.default.svc"
        namespace = "application"
      }
      syncPolicy = local.common_sync_policy
    }
  }

  depends_on = [kubernetes_manifest.kube_prometheus_stack, kubernetes_manifest.promtail]
}

resource "kubernetes_manifest" "grafana_dashboard" {
  manifest = {
    apiVersion = "argoproj.io/v1alpha1"
    kind       = "Application"
    metadata = {
      name      = "aiops-grafana-dashboard"
      namespace = var.argocd_namespace
    }
    spec = {
      project = "default"
      source = {
        repoURL        = var.repo_url
        targetRevision = var.target_revision
        path           = "grafana/manifests"
      }
      destination = {
        server    = "https://kubernetes.default.svc"
        namespace = "monitoring"
      }
      syncPolicy = local.common_sync_policy
    }
  }

  depends_on = [kubernetes_manifest.kube_prometheus_stack]
}
