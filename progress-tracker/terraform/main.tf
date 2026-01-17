terraform {
  required_providers {
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.23"
    }
  }
}

provider "kubernetes" {
  config_path = var.kubeconfig_path
}

# Namespace for progress tracker
resource "kubernetes_namespace" "progress_tracker" {
  metadata {
    name = "progress-tracker"
    labels = {
      app = "terraform-progress"
    }
  }
}

# Service Account with cluster-wide read access
resource "kubernetes_service_account" "progress_tracker" {
  metadata {
    name      = "progress-tracker"
    namespace = kubernetes_namespace.progress_tracker.metadata[0].name
  }
}

# ClusterRole for reading resources across all namespaces
resource "kubernetes_cluster_role" "progress_tracker" {
  metadata {
    name = "progress-tracker-reader"
  }

  # Read access to common resources
  rule {
    api_groups = [""]
    resources  = ["namespaces", "pods", "services", "configmaps", "secrets", "persistentvolumes", "persistentvolumeclaims"]
    verbs      = ["get", "list"]
  }

  rule {
    api_groups = ["apps"]
    resources  = ["deployments", "statefulsets", "daemonsets", "replicasets"]
    verbs      = ["get", "list"]
  }

  rule {
    api_groups = ["networking.k8s.io"]
    resources  = ["ingresses"]
    verbs      = ["get", "list"]
  }

  rule {
    api_groups = ["batch"]
    resources  = ["jobs", "cronjobs"]
    verbs      = ["get", "list"]
  }
}

# ClusterRoleBinding
resource "kubernetes_cluster_role_binding" "progress_tracker" {
  metadata {
    name = "progress-tracker-reader"
  }

  role_ref {
    api_group = "rbac.authorization.k8s.io"
    kind      = "ClusterRole"
    name      = kubernetes_cluster_role.progress_tracker.metadata[0].name
  }

  subject {
    kind      = "ServiceAccount"
    name      = kubernetes_service_account.progress_tracker.metadata[0].name
    namespace = kubernetes_namespace.progress_tracker.metadata[0].name
  }
}

# ConfigMap with CLI script
resource "kubernetes_config_map" "cli_script" {
  metadata {
    name      = "cli-script"
    namespace = kubernetes_namespace.progress_tracker.metadata[0].name
  }

  data = {
    "terraform-progress" = file("${path.module}/../app/cli.py")
  }
}

# Deployment
resource "kubernetes_deployment" "progress_tracker" {
  metadata {
    name      = "progress-tracker"
    namespace = kubernetes_namespace.progress_tracker.metadata[0].name
    labels = {
      app = "progress-tracker"
    }
  }

  spec {
    replicas = 1

    selector {
      match_labels = {
        app = "progress-tracker"
      }
    }

    template {
      metadata {
        labels = {
          app = "progress-tracker"
        }
      }

      spec {
        service_account_name = kubernetes_service_account.progress_tracker.metadata[0].name

        container {
          name  = "tracker"
          image = var.tracker_image

          port {
            container_port = 8080
          }

          env {
            name  = "PORT"
            value = "8080"
          }

          resources {
            limits = {
              cpu    = "200m"
              memory = "256Mi"
            }
            requests = {
              cpu    = "50m"
              memory = "128Mi"
            }
          }

          # Mount Docker socket for Docker checks
          volume_mount {
            name       = "docker-socket"
            mount_path = "/var/run/docker.sock"
          }

          liveness_probe {
            http_get {
              path = "/api/health"
              port = 8080
            }
            initial_delay_seconds = 30
            period_seconds        = 30
          }

          readiness_probe {
            http_get {
              path = "/api/health"
              port = 8080
            }
            initial_delay_seconds = 10
            period_seconds        = 10
          }
        }

        # Docker socket for container checks
        volume {
          name = "docker-socket"
          host_path {
            path = "/var/run/docker.sock"
            type = "Socket"
          }
        }
      }
    }
  }
}

# Service
resource "kubernetes_service" "progress_tracker" {
  metadata {
    name      = "progress-tracker"
    namespace = kubernetes_namespace.progress_tracker.metadata[0].name
  }

  spec {
    selector = {
      app = "progress-tracker"
    }

    port {
      port        = 8080
      target_port = 8080
      node_port   = var.tracker_port
    }

    type = "NodePort"
  }
}
