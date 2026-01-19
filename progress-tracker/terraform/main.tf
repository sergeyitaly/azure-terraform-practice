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

# ConfigMap with CLI script (optional)
resource "kubernetes_config_map" "cli_script" {
  metadata {
    name      = "cli-script"
    namespace = kubernetes_namespace.progress_tracker.metadata[0].name
  }

  data = {
    "terraform-progress" = file("${path.module}/../app/cli.py")
  }
}

# ConfigMap for persistent task completions (survives terraform destroy of tasks)
resource "kubernetes_config_map" "task_completions" {
  metadata {
    name      = "task-completions"
    namespace = kubernetes_namespace.progress_tracker.metadata[0].name
    labels = {
      app     = "progress-tracker"
      purpose = "persistent-completions"
    }
  }

  data = {
    completed = "[]"
  }

  # Ignore changes to data since the app updates this
  lifecycle {
    ignore_changes = [data]
  }
}

# Role for managing task completions ConfigMap in progress-tracker namespace
resource "kubernetes_role" "completion_manager" {
  metadata {
    name      = "completion-manager"
    namespace = kubernetes_namespace.progress_tracker.metadata[0].name
  }

  rule {
    api_groups     = [""]
    resources      = ["configmaps"]
    resource_names = ["task-completions"]
    verbs          = ["get", "patch", "update", "delete", "create"]
  }
}

# RoleBinding for completion manager
resource "kubernetes_role_binding" "completion_manager" {
  metadata {
    name      = "completion-manager"
    namespace = kubernetes_namespace.progress_tracker.metadata[0].name
  }

  role_ref {
    api_group = "rbac.authorization.k8s.io"
    kind      = "Role"
    name      = kubernetes_role.completion_manager.metadata[0].name
  }

  subject {
    kind      = "ServiceAccount"
    name      = kubernetes_service_account.progress_tracker.metadata[0].name
    namespace = kubernetes_namespace.progress_tracker.metadata[0].name
  }
}

# Deployment with fixes
resource "kubernetes_deployment" "progress_tracker" {
  metadata {
    name      = "progress-tracker"
    namespace = kubernetes_namespace.progress_tracker.metadata[0].name
    labels = {
      app = "progress-tracker"
    }
  }

  # Pi4 4GB: Allow time for image import and startup
  timeouts {
    create = "10m"
    update = "10m"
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
          name              = "tracker"
          image             = "terraform-progress:latest" # Use local image name
          image_pull_policy = "IfNotPresent"              # Changed from "Never"

          port {
            container_port = 8080
          }

          env {
            name  = "PORT"
            value = "8080"
          }

          env {
            name  = "RASPBERRY_PI_IP"
            value = var.raspberry_pi_ip
          }

          resources {
            limits = {
              cpu    = "200m"
              memory = "256Mi"
            }
            requests = {
              cpu    = "100m"
              memory = "128Mi"
            }
          }


          liveness_probe {
            http_get {
              path = "/api/health"
              port = 8080
            }
            initial_delay_seconds = 30
            period_seconds        = 20
            timeout_seconds       = 5
            failure_threshold     = 3
          }
          readiness_probe {
            http_get {
              path = "/api/health"
              port = 8080
            }
            initial_delay_seconds = 60 # Increased for Raspberry Pi
            period_seconds        = 15
            timeout_seconds       = 10 # Increased timeout
            failure_threshold     = 10 # More retries
          }

          # Add startup probe for slower Raspberry Pi
          startup_probe {
            http_get {
              path = "/api/health"
              port = 8080
            }
            initial_delay_seconds = 30
            period_seconds        = 10
            timeout_seconds       = 10
            failure_threshold     = 15
          }
        }

        security_context {
          run_as_user  = 1000
          run_as_group = 1000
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