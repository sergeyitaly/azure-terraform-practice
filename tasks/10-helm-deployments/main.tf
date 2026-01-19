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

# Generate random password for Redis
resource "random_password" "redis_password" {
  length  = 16
  special = false
}

# ============================================
# Namespaces
# ============================================

resource "kubernetes_namespace" "k8s_demo" {
  metadata {
    name = "k8s-demo-10"
    labels = {
      task       = "10"
      managed-by = "terraform"
    }
  }
}

resource "kubernetes_namespace" "simple_apps" {
  metadata {
    name = "simple-apps-10"
    labels = {
      task       = "10"
      managed-by = "terraform"
    }
  }
}

# ============================================
# Simple Nginx Deployment
# ============================================

resource "kubernetes_deployment" "nginx" {
  metadata {
    name      = "nginx"
    namespace = kubernetes_namespace.simple_apps.metadata[0].name
    labels = {
      app     = "nginx"
      managed = "terraform"
    }
  }

  spec {
    replicas = 1

    selector {
      match_labels = {
        app = "nginx"
      }
    }

    template {
      metadata {
        labels = {
          app = "nginx"
        }
      }

      spec {
        container {
          name  = "nginx"
          image = "nginx:alpine"

          port {
            container_port = 80
          }

          resources {
            limits = {
              cpu    = "100m"
              memory = "64Mi"
            }
            requests = {
              cpu    = "25m"
              memory = "32Mi"
            }
          }
        }
      }
    }
  }
}

resource "kubernetes_service" "nginx" {
  metadata {
    name      = "nginx"
    namespace = kubernetes_namespace.simple_apps.metadata[0].name
  }

  spec {
    selector = {
      app = "nginx"
    }

    port {
      port        = 80
      target_port = 80
      node_port   = 30888
    }

    type = "NodePort"
  }
}

# ============================================
# Simple Redis Deployment
# ============================================

resource "kubernetes_deployment" "redis" {
  metadata {
    name      = "redis"
    namespace = kubernetes_namespace.simple_apps.metadata[0].name
    labels = {
      app     = "redis"
      managed = "terraform"
    }
  }

  spec {
    replicas = 1

    selector {
      match_labels = {
        app = "redis"
      }
    }

    template {
      metadata {
        labels = {
          app = "redis"
        }
      }

      spec {
        container {
          name  = "redis"
          image = "redis:alpine"

          port {
            container_port = 6379
          }

          env {
            name  = "REDIS_PASSWORD"
            value = random_password.redis_password.result
          }

          command = ["redis-server", "--requirepass", random_password.redis_password.result]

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
        }
      }
    }
  }
}

resource "kubernetes_service" "redis" {
  metadata {
    name      = "redis"
    namespace = kubernetes_namespace.simple_apps.metadata[0].name
  }

  spec {
    selector = {
      app = "redis"
    }

    port {
      port        = 6379
      target_port = 6379
      node_port   = 30637
    }

    type = "NodePort"
  }
}

# ============================================
# ConfigMap with Deployment Information
# ============================================

resource "kubernetes_config_map" "deployment_info" {
  metadata {
    name      = "deployment-info"
    namespace = kubernetes_namespace.k8s_demo.metadata[0].name
  }

  data = {
    "task-10-info.txt" = <<-EOT
      Task 10: Kubernetes Deployments (Helm Alternative)
      =================================================

      Due to internet connectivity issues on Raspberry Pi,
      Helm deployments were replaced with native Kubernetes
      deployments using Terraform.

      Deployed Applications:
      1. Nginx Web Server
        - URL: http://192.168.1.17:30888
        - Image: nginx:alpine
        - Namespace: simple-apps-10

      2. Redis Cache
        - Port: 192.168.1.17:30637
        - Password: ${random_password.redis_password.result}
        - Namespace: simple-apps-10

      Verification Commands:
        kubectl get all -n simple-apps-10
        curl http://192.168.1.17:30888
        redis-cli -h 192.168.1.17 -p 30637 -a ${random_password.redis_password.result} PING

      This demonstrates:
      ✓ Namespace creation
      ✓ Deployment management
      ✓ Service exposure (NodePort)
      ✓ Environment variables and secrets
      ✓ Resource limits and requests
    EOT
  }

  depends_on = [
    kubernetes_deployment.nginx,
    kubernetes_deployment.redis
  ]
}

# ============================================
# ServiceAccount and RBAC (optional demo)
# ============================================

resource "kubernetes_service_account" "demo_sa" {
  metadata {
    name      = "demo-service-account"
    namespace = kubernetes_namespace.k8s_demo.metadata[0].name
  }
}

resource "kubernetes_role" "demo_role" {
  metadata {
    name      = "demo-role"
    namespace = kubernetes_namespace.k8s_demo.metadata[0].name
  }

  rule {
    api_groups = [""]
    resources  = ["pods", "configmaps"]
    verbs      = ["get", "list", "watch"]
  }
}

resource "kubernetes_role_binding" "demo_rb" {
  metadata {
    name      = "demo-role-binding"
    namespace = kubernetes_namespace.k8s_demo.metadata[0].name
  }

  role_ref {
    api_group = "rbac.authorization.k8s.io"
    kind      = "Role"
    name      = kubernetes_role.demo_role.metadata[0].name
  }

  subject {
    kind      = "ServiceAccount"
    name      = kubernetes_service_account.demo_sa.metadata[0].name
    namespace = kubernetes_namespace.k8s_demo.metadata[0].name
  }
}