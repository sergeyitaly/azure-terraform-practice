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
  config_path = var.kubeconfig_path
}

# Generate root token for dev mode
resource "random_password" "vault_token" {
  length  = 32
  special = false
}

# Vault namespace
resource "kubernetes_namespace" "vault" {
  metadata {
    name = "vault"
    labels = {
      task = "05"
    }
  }
}

# Vault ConfigMap
resource "kubernetes_config_map" "vault_config" {
  metadata {
    name      = "vault-config"
    namespace = kubernetes_namespace.vault.metadata[0].name
  }

  data = {
    "vault.hcl" = <<-EOT
      ui = true

      listener "tcp" {
        address     = "0.0.0.0:8200"
        tls_disable = 1
      }

      storage "file" {
        path = "/vault/data"
      }

      disable_mlock = true

      api_addr = "http://0.0.0.0:8200"
    EOT
  }
}

# Vault Persistent Volume
resource "kubernetes_persistent_volume" "vault" {
  metadata {
    name = "vault-pv"
  }

  spec {
    capacity = {
      storage = "1Gi"
    }

    access_modes = ["ReadWriteOnce"]

    persistent_volume_source {
      host_path {
        path = "/opt/vault-data"
        type = "DirectoryOrCreate"
      }
    }

    storage_class_name = "manual"
  }
}

# Vault PVC
resource "kubernetes_persistent_volume_claim" "vault" {
  metadata {
    name      = "vault-pvc"
    namespace = kubernetes_namespace.vault.metadata[0].name
  }

  spec {
    access_modes = ["ReadWriteOnce"]

    resources {
      requests = {
        storage = "1Gi"
      }
    }

    storage_class_name = "manual"
    volume_name        = kubernetes_persistent_volume.vault.metadata[0].name
  }
}

# Vault Service Account
resource "kubernetes_service_account" "vault" {
  metadata {
    name      = "vault"
    namespace = kubernetes_namespace.vault.metadata[0].name
  }
}

# Vault Deployment (Dev Mode for simplicity)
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

    template {
      metadata {
        labels = {
          app = "vault"
        }
      }

      spec {
        service_account_name = kubernetes_service_account.vault.metadata[0].name

        security_context {
          fs_group = 1000
        }

        container {
          name  = "vault"
          image = "hashicorp/vault:1.15"

          # Dev mode for easy setup (not for production!)
          args = [
            "server",
            "-dev",
            "-dev-root-token-id=${random_password.vault_token.result}",
            "-dev-listen-address=0.0.0.0:8200"
          ]

          port {
            container_port = 8200
            name           = "http"
          }

          env {
            name  = "VAULT_DEV_ROOT_TOKEN_ID"
            value = random_password.vault_token.result
          }

          env {
            name  = "VAULT_ADDR"
            value = "http://127.0.0.1:8200"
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

          volume_mount {
            name       = "data"
            mount_path = "/vault/data"
          }

          volume_mount {
            name       = "config"
            mount_path = "/vault/config"
          }

          readiness_probe {
            http_get {
              path = "/v1/sys/health?standbyok=true"
              port = 8200
            }
            initial_delay_seconds = 5
            period_seconds        = 5
          }

          liveness_probe {
            http_get {
              path = "/v1/sys/health?standbyok=true"
              port = 8200
            }
            initial_delay_seconds = 30
            period_seconds        = 10
          }
        }

        volume {
          name = "data"
          persistent_volume_claim {
            claim_name = kubernetes_persistent_volume_claim.vault.metadata[0].name
          }
        }

        volume {
          name = "config"
          config_map {
            name = kubernetes_config_map.vault_config.metadata[0].name
          }
        }
      }
    }
  }
}

# Vault Service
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
      node_port   = var.vault_node_port
    }

    type = "NodePort"
  }
}

# Create a demo secret using local-exec
resource "null_resource" "create_demo_secrets" {
  depends_on = [kubernetes_deployment.vault]

  provisioner "local-exec" {
    command = <<-EOT
      sleep 30  # Wait for Vault to be ready
      export VAULT_ADDR="http://${var.raspberry_pi_ip}:${var.vault_node_port}"
      export VAULT_TOKEN="${random_password.vault_token.result}"

      # Create demo secrets
      curl -s -H "X-Vault-Token: $VAULT_TOKEN" \
        -X POST \
        -d '{"data":{"username":"demo-user","password":"demo-password"}}' \
        $VAULT_ADDR/v1/secret/data/demo/credentials || true

      curl -s -H "X-Vault-Token: $VAULT_TOKEN" \
        -X POST \
        -d '{"data":{"api_key":"sk-demo-12345","environment":"development"}}' \
        $VAULT_ADDR/v1/secret/data/demo/api-config || true
    EOT
  }
}
