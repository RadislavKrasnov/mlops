locals {
  common_sync_policy = {
    automated = {
      prune    = true
      selfHeal = true
    }
    syncOptions = ["CreateNamespace=true", "ServerSideApply=true"]
  }
}

resource "kubernetes_secret" "gitlab_repository" {
  count = var.git_username != "" && var.git_token != "" ? 1 : 0

  metadata {
    name      = "aiops-quality-project-gitlab-repo"
    namespace = var.argocd_namespace

    labels = {
      "argocd.argoproj.io/secret-type" = "repository"
    }
  }

  data = {
    type     = "git"
    url      = var.repo_url
    username = var.git_username
    password = var.git_token
  }

  type = "Opaque"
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

              containerSecurityContext = {
                readOnlyRootFilesystem = false
              }

              commonConfig = {
                replication_factor = 1
                path_prefix        = "/var/loki"
              }

              storage = {
                type = "filesystem"
              }

              schemaConfig = {
                configs = [
                  {
                    from         = "2024-04-01"
                    store        = "tsdb"
                    object_store = "filesystem"
                    schema       = "v13"

                    index = {
                      prefix = "loki_index_"
                      period = "24h"
                    }
                  }
                ]
              }

              rulerConfig = {
                storage = {
                  type = "local"

                  local = {
                    directory = "/var/loki/rules"
                  }
                }
              }
            }

            singleBinary = {
              replicas = 1

              persistence = {
                enabled = false
              }

              extraVolumes = [
                {
                  name = "loki-data"

                  emptyDir = {}
                }
              ]

              extraVolumeMounts = [
                {
                  name      = "loki-data"
                  mountPath = "/var/loki"
                }
              ]
            }


            read = {
              replicas = 0
            }

            write = {
              replicas = 0
            }

            backend = {
              replicas = 0
            }

            chunksCache = {
              enabled = false
            }

            resultsCache = {
              enabled = false
            }

            test = {
              enabled = false
            }

            lokiCanary = {
              enabled = false
            }

            gateway = {
              enabled = true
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
              clients = [
                {
                  url = "http://loki-gateway.logging.svc.cluster.local/loki/api/v1/push"
                }
              ]

              snippets = {
                pipelineStages = [
                  {
                    cri = {}
                  }
                ]

                # IMPORTANT:
                # Do not filter only pods with logging=promtail.
                # In a small EKS cluster, one node may not have such pods,
                # so Promtail has no targets and readiness returns 500.
                #
                # Without this filter, Promtail collects stdout logs from all pods.
                # This is acceptable for the homework/demo and makes the DaemonSet healthy.
                extraRelabelConfigs = []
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

  depends_on = [
    kubernetes_manifest.loki
  ]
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

        helm = {
          valueFiles = ["values.yaml"]
        }
      }

      destination = {
        server    = "https://kubernetes.default.svc"
        namespace = "application"
      }

      syncPolicy = local.common_sync_policy
    }
  }

  depends_on = [
    kubernetes_manifest.kube_prometheus_stack,
    kubernetes_manifest.promtail,
    kubernetes_secret.gitlab_repository
  ]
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

  depends_on = [
    kubernetes_manifest.kube_prometheus_stack,
    kubernetes_secret.gitlab_repository
  ]
}
