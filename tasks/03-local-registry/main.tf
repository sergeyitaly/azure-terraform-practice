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

# Registry namespace
resource "kubernetes_namespace" "registry" {
  metadata {
    name = "registry"
    labels = {
      task = "03"
    }
  }
}

# Persistent Volume for registry storage
resource "kubernetes_persistent_volume" "registry" {
  metadata {
    name = "registry-pv"
  }

  spec {
    capacity = {
      storage = var.storage_size
    }

    access_modes = ["ReadWriteOnce"]

    persistent_volume_source {
      host_path {
        path = "/opt/registry-data"
        type = "DirectoryOrCreate"
      }
    }

    storage_class_name = "manual"
  }
}

# Persistent Volume Claim
resource "kubernetes_persistent_volume_claim" "registry" {
  metadata {
    name      = "registry-pvc"
    namespace = kubernetes_namespace.registry.metadata[0].name
  }

  spec {
    access_modes = ["ReadWriteOnce"]

    resources {
      requests = {
        storage = var.storage_size
      }
    }

    storage_class_name = "manual"
    volume_name        = kubernetes_persistent_volume.registry.metadata[0].name
  }
}

# Registry ConfigMap
resource "kubernetes_config_map" "registry_config" {
  metadata {
    name      = "registry-config"
    namespace = kubernetes_namespace.registry.metadata[0].name
  }

  data = {
    "config.yml" = <<-EOT
      version: 0.1
      log:
        fields:
          service: registry
      storage:
        cache:
          blobdescriptor: inmemory
        filesystem:
          rootdirectory: /var/lib/registry
        delete:
          enabled: true
      http:
        addr: :5000
        headers:
          X-Content-Type-Options: [nosniff]
      health:
        storagedriver:
          enabled: true
          interval: 10s
          threshold: 3
    EOT
  }
}

# Registry Deployment
resource "kubernetes_deployment" "registry" {
  metadata {
    name      = "registry"
    namespace = kubernetes_namespace.registry.metadata[0].name
  }

  timeouts {
    create = "10m"
    update = "10m"
  }

  spec {
    replicas = 1

    selector {
      match_labels = {
        app = "registry"
      }
    }

    template {
      metadata {
        labels = {
          app = "registry"
        }
      }

      spec {
        container {
          name  = "registry"
          image = "registry:2"

          port {
            container_port = 5000
          }

          env {
            name  = "REGISTRY_STORAGE_DELETE_ENABLED"
            value = "true"
          }

          resources {
            limits = {
              cpu    = "200m"
              memory = "128Mi"
            }
            requests = {
              cpu    = "50m"
              memory = "64Mi"
            }
          }

          volume_mount {
            name       = "data"
            mount_path = "/var/lib/registry"
          }

          volume_mount {
            name       = "config"
            mount_path = "/etc/docker/registry"
          }

          liveness_probe {
            http_get {
              path = "/"
              port = 5000
            }
            initial_delay_seconds = 30
            period_seconds        = 10
          }

          readiness_probe {
            http_get {
              path = "/"
              port = 5000
            }
            initial_delay_seconds = 10
            period_seconds        = 5
          }
        }

        volume {
          name = "data"
          persistent_volume_claim {
            claim_name = kubernetes_persistent_volume_claim.registry.metadata[0].name
          }
        }

        volume {
          name = "config"
          config_map {
            name = kubernetes_config_map.registry_config.metadata[0].name
          }
        }
      }
    }
  }
}

# Registry Service
resource "kubernetes_service" "registry" {
  metadata {
    name      = "registry"
    namespace = kubernetes_namespace.registry.metadata[0].name
  }

  spec {
    selector = {
      app = "registry"
    }

    port {
      port        = 5000
      target_port = 5000
      node_port   = var.registry_node_port
    }

    type = "NodePort"
  }
}

# Registry UI (optional web interface)
resource "kubernetes_deployment" "registry_ui" {
  count = var.deploy_ui ? 1 : 0

  metadata {
    name      = "registry-ui"
    namespace = kubernetes_namespace.registry.metadata[0].name
  }

  spec {
    replicas = 1

    selector {
      match_labels = {
        app = "registry-ui"
      }
    }

    template {
      metadata {
        labels = {
          app = "registry-ui"
        }
      }

      spec {
        container {
          name  = "registry-ui"
          image = "joxit/docker-registry-ui:latest"

          port {
            container_port = 80
          }

          env {
            name  = "REGISTRY_TITLE"
            value = "Raspberry Pi Registry"
          }

          env {
            name  = "REGISTRY_URL"
            value = "http://${var.raspberry_pi_ip}:${var.registry_node_port}"
          }

          env {
            name  = "SINGLE_REGISTRY"
            value = "true"
          }

          resources {
            limits = {
              cpu    = "100m"
              memory = "64Mi"
            }
            requests = {
              cpu    = "50m"
              memory = "32Mi"
            }
          }
        }
      }
    }
  }
}

# Registry UI Service
resource "kubernetes_service" "registry_ui" {
  count = var.deploy_ui ? 1 : 0

  metadata {
    name      = "registry-ui"
    namespace = kubernetes_namespace.registry.metadata[0].name
  }

  spec {
    selector = {
      app = "registry-ui"
    }

    port {
      port        = 80
      target_port = 80
      node_port   = var.registry_ui_node_port
    }

    type = "NodePort"
  }
}
