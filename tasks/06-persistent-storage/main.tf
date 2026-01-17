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

# Storage demo namespace
resource "kubernetes_namespace" "storage_demo" {
  metadata {
    name = "storage-demo"
    labels = {
      task = "06"
    }
  }
}

# ============================================
# Example 1: Shared HostPath Volume
# ============================================

resource "kubernetes_persistent_volume" "shared_pv" {
  metadata {
    name = "shared-pv"
    labels = {
      type = "shared"
    }
  }

  spec {
    capacity = {
      storage = "1Gi"
    }

    access_modes       = ["ReadWriteMany"]
    storage_class_name = "manual"

    persistent_volume_source {
      host_path {
        path = "/opt/k8s-storage/shared-data"
        type = "DirectoryOrCreate"
      }
    }
  }
}

resource "kubernetes_persistent_volume_claim" "shared_pvc" {
  metadata {
    name      = "shared-pvc"
    namespace = kubernetes_namespace.storage_demo.metadata[0].name
  }

  spec {
    access_modes       = ["ReadWriteMany"]
    storage_class_name = "manual"

    resources {
      requests = {
        storage = "1Gi"
      }
    }

    volume_name = kubernetes_persistent_volume.shared_pv.metadata[0].name
  }
}

# Writer application
resource "kubernetes_deployment" "writer_app" {
  metadata {
    name      = "writer-app"
    namespace = kubernetes_namespace.storage_demo.metadata[0].name
  }

  spec {
    replicas = 1

    selector {
      match_labels = {
        app = "writer"
      }
    }

    template {
      metadata {
        labels = {
          app = "writer"
        }
      }

      spec {
        container {
          name  = "writer"
          image = "busybox:latest"

          command = ["/bin/sh", "-c"]
          args    = ["while true; do echo \"$(date): Writer is alive\" >> /data/messages.txt; sleep 60; done"]

          volume_mount {
            name       = "shared-storage"
            mount_path = "/data"
          }

          resources {
            limits = {
              cpu    = "50m"
              memory = "64Mi"
            }
          }
        }

        volume {
          name = "shared-storage"
          persistent_volume_claim {
            claim_name = kubernetes_persistent_volume_claim.shared_pvc.metadata[0].name
          }
        }
      }
    }
  }
}

# Reader application (shares the same volume)
resource "kubernetes_deployment" "reader_app" {
  metadata {
    name      = "reader-app"
    namespace = kubernetes_namespace.storage_demo.metadata[0].name
  }

  spec {
    replicas = 1

    selector {
      match_labels = {
        app = "reader"
      }
    }

    template {
      metadata {
        labels = {
          app = "reader"
        }
      }

      spec {
        container {
          name  = "reader"
          image = "busybox:latest"

          command = ["/bin/sh", "-c"]
          args    = ["while true; do echo '=== Messages ==='; cat /shared-data/messages.txt 2>/dev/null || echo 'No messages yet'; sleep 30; done"]

          volume_mount {
            name       = "shared-storage"
            mount_path = "/shared-data"
            read_only  = true
          }

          resources {
            limits = {
              cpu    = "50m"
              memory = "64Mi"
            }
          }
        }

        volume {
          name = "shared-storage"
          persistent_volume_claim {
            claim_name = kubernetes_persistent_volume_claim.shared_pvc.metadata[0].name
          }
        }
      }
    }
  }
}

# ============================================
# Example 2: Database with dedicated storage
# ============================================

resource "kubernetes_persistent_volume" "database_pv" {
  metadata {
    name = "database-pv"
    labels = {
      type = "database"
    }
  }

  spec {
    capacity = {
      storage = "2Gi"
    }

    access_modes       = ["ReadWriteOnce"]
    storage_class_name = "manual"

    persistent_volume_source {
      host_path {
        path = "/opt/k8s-storage/database"
        type = "DirectoryOrCreate"
      }
    }
  }
}

resource "kubernetes_persistent_volume_claim" "database_pvc" {
  metadata {
    name      = "database-pvc"
    namespace = kubernetes_namespace.storage_demo.metadata[0].name
  }

  spec {
    access_modes       = ["ReadWriteOnce"]
    storage_class_name = "manual"

    resources {
      requests = {
        storage = "2Gi"
      }
    }

    volume_name = kubernetes_persistent_volume.database_pv.metadata[0].name
  }
}

# PostgreSQL with persistent storage
resource "kubernetes_deployment" "postgres" {
  metadata {
    name      = "postgres"
    namespace = kubernetes_namespace.storage_demo.metadata[0].name
  }

  spec {
    replicas = 1

    selector {
      match_labels = {
        app = "postgres"
      }
    }

    template {
      metadata {
        labels = {
          app = "postgres"
        }
      }

      spec {
        container {
          name  = "postgres"
          image = "postgres:15-alpine"

          port {
            container_port = 5432
          }

          env {
            name  = "POSTGRES_USER"
            value = "admin"
          }

          env {
            name  = "POSTGRES_PASSWORD"
            value = var.postgres_password
          }

          env {
            name  = "POSTGRES_DB"
            value = "demo"
          }

          env {
            name  = "PGDATA"
            value = "/var/lib/postgresql/data/pgdata"
          }

          volume_mount {
            name       = "postgres-storage"
            mount_path = "/var/lib/postgresql/data"
          }

          resources {
            limits = {
              cpu    = "500m"
              memory = "256Mi"
            }
            requests = {
              cpu    = "100m"
              memory = "128Mi"
            }
          }

          liveness_probe {
            exec {
              command = ["pg_isready", "-U", "admin", "-d", "demo"]
            }
            initial_delay_seconds = 30
            period_seconds        = 10
          }
        }

        volume {
          name = "postgres-storage"
          persistent_volume_claim {
            claim_name = kubernetes_persistent_volume_claim.database_pvc.metadata[0].name
          }
        }
      }
    }
  }
}

resource "kubernetes_service" "postgres" {
  metadata {
    name      = "postgres"
    namespace = kubernetes_namespace.storage_demo.metadata[0].name
  }

  spec {
    selector = {
      app = "postgres"
    }

    port {
      port        = 5432
      target_port = 5432
      node_port   = var.postgres_node_port
    }

    type = "NodePort"
  }
}

# ============================================
# Example 3: MinIO (S3-compatible storage)
# ============================================

resource "kubernetes_persistent_volume" "minio_pv" {
  metadata {
    name = "minio-pv"
    labels = {
      type = "minio"
    }
  }

  spec {
    capacity = {
      storage = "5Gi"
    }

    access_modes       = ["ReadWriteOnce"]
    storage_class_name = "manual"

    persistent_volume_source {
      host_path {
        path = "/opt/k8s-storage/minio"
        type = "DirectoryOrCreate"
      }
    }
  }
}

resource "kubernetes_persistent_volume_claim" "minio_pvc" {
  metadata {
    name      = "minio-pvc"
    namespace = kubernetes_namespace.storage_demo.metadata[0].name
  }

  spec {
    access_modes       = ["ReadWriteOnce"]
    storage_class_name = "manual"

    resources {
      requests = {
        storage = "5Gi"
      }
    }

    volume_name = kubernetes_persistent_volume.minio_pv.metadata[0].name
  }
}

resource "kubernetes_deployment" "minio" {
  metadata {
    name      = "minio"
    namespace = kubernetes_namespace.storage_demo.metadata[0].name
  }

  spec {
    replicas = 1

    selector {
      match_labels = {
        app = "minio"
      }
    }

    template {
      metadata {
        labels = {
          app = "minio"
        }
      }

      spec {
        container {
          name  = "minio"
          image = "minio/minio:latest"

          args = ["server", "/data", "--console-address", ":9001"]

          port {
            container_port = 9000
            name           = "api"
          }

          port {
            container_port = 9001
            name           = "console"
          }

          env {
            name  = "MINIO_ROOT_USER"
            value = "minioadmin"
          }

          env {
            name  = "MINIO_ROOT_PASSWORD"
            value = "minioadmin"
          }

          volume_mount {
            name       = "minio-storage"
            mount_path = "/data"
          }

          resources {
            limits = {
              cpu    = "500m"
              memory = "512Mi"
            }
            requests = {
              cpu    = "100m"
              memory = "256Mi"
            }
          }

          liveness_probe {
            http_get {
              path = "/minio/health/live"
              port = 9000
            }
            initial_delay_seconds = 30
            period_seconds        = 20
          }
        }

        volume {
          name = "minio-storage"
          persistent_volume_claim {
            claim_name = kubernetes_persistent_volume_claim.minio_pvc.metadata[0].name
          }
        }
      }
    }
  }
}

resource "kubernetes_service" "minio" {
  metadata {
    name      = "minio"
    namespace = kubernetes_namespace.storage_demo.metadata[0].name
  }

  spec {
    selector = {
      app = "minio"
    }

    port {
      name        = "console"
      port        = 9001
      target_port = 9001
      node_port   = var.minio_console_node_port
    }

    port {
      name        = "api"
      port        = 9000
      target_port = 9000
      node_port   = var.minio_api_node_port
    }

    type = "NodePort"
  }
}
