terraform {
  required_providers {
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.23"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.5"
    }
  }
}

provider "kubernetes" {
  config_path = "~/.kube/pi-config"
}

# Generate root token
resource "random_password" "vault_token" {
  length  = 24
  special = false
}

resource "kubernetes_namespace" "vault" {
  metadata {
    name = "vault"
  }
}

resource "kubernetes_persistent_volume" "vault_pv" {
  metadata {
    name = "vault-pv"
  }

  spec {
    storage_class_name = "manual"
    capacity = {
      storage = "1Gi"
    }
    access_modes                     = ["ReadWriteOnce"]
    persistent_volume_reclaim_policy = "Retain"

    persistent_volume_source {
      host_path {
        path = "/opt/vault-data"
      }
    }

    node_affinity {
      required {
        node_selector_term {
          match_expressions {
            key      = "kubernetes.io/hostname"
            operator = "In"
            values   = ["pi"]
          }
        }
      }
    }
  }
}

resource "kubernetes_persistent_volume_claim" "vault_pvc" {
  metadata {
    name      = "vault-pvc"
    namespace = kubernetes_namespace.vault.metadata[0].name
  }

  spec {
    storage_class_name = "manual"
    access_modes       = ["ReadWriteOnce"]

    resources {
      requests = {
        storage = "1Gi"
      }
    }

    volume_name = kubernetes_persistent_volume.vault_pv.metadata[0].name
  }

  depends_on = [kubernetes_persistent_volume.vault_pv]
}

resource "kubernetes_config_map" "vault_config" {
  metadata {
    name      = "vault-config"
    namespace = kubernetes_namespace.vault.metadata[0].name
  }

  data = {
    "vault.hcl" = <<-EOT
    ui = true

    # Dev mode handles the listener, so we only configure storage
    # storage "file" is ignored in dev mode, but kept for reference
    storage "file" {
      path = "/vault/data"
    }

    disable_mlock = true
    EOT
  }
}

resource "kubernetes_service_account" "vault" {
  metadata {
    name      = "vault"
    namespace = kubernetes_namespace.vault.metadata[0].name
  }
}

resource "kubernetes_deployment" "vault" {
  metadata {
    name      = "vault"
    namespace = kubernetes_namespace.vault.metadata[0].name
  }

  spec {
    replicas = 1

    selector {
      match_labels = {
        app = "vault"
      }
    }

    strategy {
      type = "RollingUpdate"

      rolling_update {
        max_surge       = 1
        max_unavailable = 0
      }
    }

    template {
      metadata {
        labels = {
          app = "vault"
        }
      }

      spec {
        service_account_name = "vault"

        container {
          name              = "vault"
          image             = "hashicorp/vault:1.15.5"
          image_pull_policy = "IfNotPresent"

          # Development mode with config file
          args = [
            "server",
            "-config=/vault/config/vault.hcl",
            "-dev",
            "-dev-root-token-id=${random_password.vault_token.result}"
          ]

          port {
            container_port = 8200
            name           = "http"
          }

          port {
            container_port = 8201
            name           = "cluster"
          }

          env {
            name  = "VAULT_DEV_ROOT_TOKEN_ID"
            value = random_password.vault_token.result
          }

          env {
            name  = "VAULT_ADDR"
            value = "http://127.0.0.1:8200"
          }

          env {
            name  = "SKIP_SETCAP"
            value = "true"
          }

          # Reasonable resources for Raspberry Pi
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

          # Mount config
          volume_mount {
            name       = "config"
            mount_path = "/vault/config"
            read_only  = true
          }

          # Mount data volume
          volume_mount {
            name       = "data"
            mount_path = "/vault/data"
          }

          # Simple readiness probe
          readiness_probe {
            http_get {
              path = "/v1/sys/health"
              port = 8200
            }
            initial_delay_seconds = 10
            period_seconds        = 10
            failure_threshold     = 5
            timeout_seconds       = 5
          }

          # Startup probe (Kubernetes 1.16+)
          startup_probe {
            http_get {
              path = "/v1/sys/health"
              port = 8200
            }
            failure_threshold = 30
            period_seconds    = 10
            timeout_seconds   = 5 # ADD THIS
          }

          # ADD LIVENESS PROBE
          liveness_probe {
            http_get {
              path = "/v1/sys/health"
              port = 8200
            }
            initial_delay_seconds = 30
            period_seconds        = 30
            failure_threshold     = 3
            timeout_seconds       = 5
          }
        }

        # Config volume
        volume {
          name = "config"
          config_map {
            name         = kubernetes_config_map.vault_config.metadata[0].name
            default_mode = "0644"
          }
        }

        # Data volume from PVC
        volume {
          name = "data"
          persistent_volume_claim {
            claim_name = kubernetes_persistent_volume_claim.vault_pvc.metadata[0].name
          }
        }
      }
    }
  }

  timeouts {
    create = "10m"
    update = "10m"
  }

  depends_on = [kubernetes_persistent_volume_claim.vault_pvc]
}



# 7. Service (vault namespace) - NodePort: 30820 - ✓
resource "kubernetes_service" "vault" {
  metadata {
    name      = "vault"
    namespace = kubernetes_namespace.vault.metadata[0].name
  }

  spec {
    selector = {
      app = "vault"
    }

    port {
      name        = "http"
      port        = 8200
      target_port = 8200
      node_port   = 30820
    }

    type = "NodePort"
  }
}
