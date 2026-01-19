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

# Demo namespace
resource "kubernetes_namespace" "ingress_demo" {
  metadata {
    name = "ingress-demo"
    labels = {
      task = "07"
    }
  }
}

# Ingress Controller namespace
resource "kubernetes_namespace" "ingress_nginx" {
  metadata {
    name = "ingress-nginx"
  }
}

# ============================================
# NGINX Ingress Controller
# ============================================

resource "kubernetes_service_account" "ingress_nginx" {
  metadata {
    name      = "ingress-nginx"
    namespace = kubernetes_namespace.ingress_nginx.metadata[0].name
  }
}

resource "kubernetes_cluster_role" "ingress_nginx" {
  metadata {
    name = "ingress-nginx"
  }

  rule {
    api_groups = [""]
    resources  = ["configmaps", "endpoints", "nodes", "pods", "secrets", "namespaces"]
    verbs      = ["get", "list", "watch"]
  }

  rule {
    api_groups = [""]
    resources  = ["nodes"]
    verbs      = ["get"]
  }

  rule {
    api_groups = [""]
    resources  = ["services"]
    verbs      = ["get", "list", "watch"]
  }

  rule {
    api_groups = ["networking.k8s.io"]
    resources  = ["ingresses", "ingressclasses"]
    verbs      = ["get", "list", "watch"]
  }

  rule {
    api_groups = ["networking.k8s.io"]
    resources  = ["ingresses/status"]
    verbs      = ["update"]
  }

  rule {
    api_groups = [""]
    resources  = ["events"]
    verbs      = ["create", "patch"]
  }
}

resource "kubernetes_cluster_role_binding" "ingress_nginx" {
  metadata {
    name = "ingress-nginx"
  }

  role_ref {
    api_group = "rbac.authorization.k8s.io"
    kind      = "ClusterRole"
    name      = kubernetes_cluster_role.ingress_nginx.metadata[0].name
  }

  subject {
    kind      = "ServiceAccount"
    name      = kubernetes_service_account.ingress_nginx.metadata[0].name
    namespace = kubernetes_namespace.ingress_nginx.metadata[0].name
  }
}

resource "kubernetes_config_map" "ingress_nginx" {
  metadata {
    name      = "ingress-nginx-controller"
    namespace = kubernetes_namespace.ingress_nginx.metadata[0].name
  }

  data = {
    "use-forwarded-headers" = "true"
  }
}

resource "kubernetes_deployment" "ingress_nginx_controller" {
  metadata {
    name      = "ingress-nginx-controller"
    namespace = kubernetes_namespace.ingress_nginx.metadata[0].name
  }

  timeouts {
    create = "10m"
    update = "10m"
  }

  spec {
    replicas = 1

    selector {
      match_labels = {
        "app.kubernetes.io/component" = "controller"
        "app.kubernetes.io/name"      = "ingress-nginx"
      }
    }

    template {
      metadata {
        labels = {
          "app.kubernetes.io/component" = "controller"
          "app.kubernetes.io/name"      = "ingress-nginx"
        }
      }

      spec {
        service_account_name = kubernetes_service_account.ingress_nginx.metadata[0].name

        # Required for ingress-nginx
        security_context {
          run_as_user = 101
          fs_group    = 101
        }

        container {
          name  = "controller"
          image = "registry.k8s.io/ingress-nginx/controller:v1.9.4"

          args = [
            "/nginx-ingress-controller",
            "--configmap=$(POD_NAMESPACE)/ingress-nginx-controller",
            "--publish-service=$(POD_NAMESPACE)/ingress-nginx-controller",
            "--election-id=ingress-controller-leader",
            "--controller-class=k8s.io/ingress-nginx",
            "--ingress-class=nginx",
            "--watch-ingress-without-class=true"
          ]

          env {
            name = "POD_NAME"
            value_from {
              field_ref {
                field_path = "metadata.name"
              }
            }
          }

          env {
            name = "POD_NAMESPACE"
            value_from {
              field_ref {
                field_path = "metadata.namespace"
              }
            }
          }

          env {
            name  = "LD_PRELOAD"
            value = "/usr/local/lib/libmimalloc.so"
          }

          port {
            name           = "http"
            container_port = 80
          }

          port {
            name           = "https"
            container_port = 443
          }

          port {
            name           = "healthz"
            container_port = 10254
          }

          resources {
            limits = {
              cpu    = "500m"
              memory = "256Mi" # Increased - ingress-nginx needs at least 128Mi
            }
            requests = {
              cpu    = "100m"
              memory = "128Mi"
            }
          }

          liveness_probe {
            http_get {
              path = "/healthz"
              port = 10254
            }
            initial_delay_seconds = 60 # Increased for Pi
            period_seconds        = 10
            timeout_seconds       = 5
            failure_threshold     = 3
          }

          readiness_probe {
            http_get {
              path = "/healthz"
              port = 10254
            }
            initial_delay_seconds = 30 # Increased for Pi
            period_seconds        = 10
            timeout_seconds       = 5
            failure_threshold     = 3
          }

          security_context {
            allow_privilege_escalation = true
            capabilities {
              add  = ["NET_BIND_SERVICE"]
              drop = ["ALL"]
            }
            run_as_user = 101
          }
        }
      }
    }
  }
}

resource "kubernetes_service" "ingress_nginx_controller" {
  metadata {
    name      = "ingress-nginx-controller"
    namespace = kubernetes_namespace.ingress_nginx.metadata[0].name
  }

  spec {
    selector = {
      "app.kubernetes.io/component" = "controller"
      "app.kubernetes.io/name"      = "ingress-nginx"
    }

    port {
      name        = "http"
      port        = 80
      target_port = 80
      node_port   = var.ingress_http_port
    }

    port {
      name        = "https"
      port        = 443
      target_port = 443
      node_port   = var.ingress_https_port
    }

    type = "NodePort"
  }
}

resource "kubernetes_ingress_class" "nginx" {
  metadata {
    name = "nginx"
  }

  spec {
    controller = "k8s.io/ingress-nginx"
  }
}

# ============================================
# Demo Applications
# ============================================

# App 1
resource "kubernetes_deployment" "app1" {
  metadata {
    name      = "app1"
    namespace = kubernetes_namespace.ingress_demo.metadata[0].name
  }

  spec {
    replicas = 2

    selector {
      match_labels = {
        app = "app1"
      }
    }

    template {
      metadata {
        labels = {
          app = "app1"
        }
      }

      spec {
        container {
          name  = "nginx"
          image = "nginx:alpine"

          port {
            container_port = 80
          }

          volume_mount {
            name       = "html"
            mount_path = "/usr/share/nginx/html"
          }

          resources {
            limits = {
              cpu    = "50m"
              memory = "32Mi"
            }
          }
        }

        init_container {
          name    = "setup"
          image   = "busybox"
          command = ["sh", "-c", "echo '<h1>App 1</h1><p>This is Application 1</p>' > /html/index.html"]

          volume_mount {
            name       = "html"
            mount_path = "/html"
          }
        }

        volume {
          name = "html"
          empty_dir {}
        }
      }
    }
  }
}

resource "kubernetes_service" "app1" {
  metadata {
    name      = "app1"
    namespace = kubernetes_namespace.ingress_demo.metadata[0].name
  }

  spec {
    selector = {
      app = "app1"
    }

    port {
      port        = 80
      target_port = 80
    }
  }
}

# App 2
resource "kubernetes_deployment" "app2" {
  metadata {
    name      = "app2"
    namespace = kubernetes_namespace.ingress_demo.metadata[0].name
  }

  spec {
    replicas = 2

    selector {
      match_labels = {
        app = "app2"
      }
    }

    template {
      metadata {
        labels = {
          app = "app2"
        }
      }

      spec {
        container {
          name  = "nginx"
          image = "nginx:alpine"

          port {
            container_port = 80
          }

          volume_mount {
            name       = "html"
            mount_path = "/usr/share/nginx/html"
          }

          resources {
            limits = {
              cpu    = "50m"
              memory = "32Mi"
            }
          }
        }

        init_container {
          name    = "setup"
          image   = "busybox"
          command = ["sh", "-c", "echo '<h1>App 2</h1><p>This is Application 2</p>' > /html/index.html"]

          volume_mount {
            name       = "html"
            mount_path = "/html"
          }
        }

        volume {
          name = "html"
          empty_dir {}
        }
      }
    }
  }
}

resource "kubernetes_service" "app2" {
  metadata {
    name      = "app2"
    namespace = kubernetes_namespace.ingress_demo.metadata[0].name
  }

  spec {
    selector = {
      app = "app2"
    }

    port {
      port        = 80
      target_port = 80
    }
  }
}

# API Service
resource "kubernetes_deployment" "api" {
  metadata {
    name      = "api"
    namespace = kubernetes_namespace.ingress_demo.metadata[0].name
  }

  spec {
    replicas = 2

    selector {
      match_labels = {
        app = "api"
      }
    }

    template {
      metadata {
        labels = {
          app = "api"
        }
      }

      spec {
        container {
          name  = "api"
          image = "nginx:alpine"

          port {
            container_port = 80
          }

          volume_mount {
            name       = "html"
            mount_path = "/usr/share/nginx/html"
          }

          resources {
            limits = {
              cpu    = "50m"
              memory = "32Mi"
            }
          }
        }

        init_container {
          name    = "setup"
          image   = "busybox"
          command = ["sh", "-c", "echo '{\"service\":\"api\",\"status\":\"ok\",\"version\":\"1.0\"}' > /html/index.html"]

          volume_mount {
            name       = "html"
            mount_path = "/html"
          }
        }

        volume {
          name = "html"
          empty_dir {}
        }
      }
    }
  }
}

resource "kubernetes_service" "api" {
  metadata {
    name      = "api"
    namespace = kubernetes_namespace.ingress_demo.metadata[0].name
  }

  spec {
    selector = {
      app = "api"
    }

    port {
      port        = 80
      target_port = 80
    }
  }
}

# ============================================
# Ingress Resources
# ============================================

# Path-based routing
resource "kubernetes_ingress_v1" "path_based" {
  metadata {
    name      = "path-based-ingress"
    namespace = kubernetes_namespace.ingress_demo.metadata[0].name
    annotations = {
      "nginx.ingress.kubernetes.io/rewrite-target" = "/"
    }
  }

  spec {
    ingress_class_name = "nginx"

    rule {
      http {
        path {
          path      = "/"
          path_type = "Prefix"

          backend {
            service {
              name = kubernetes_service.app1.metadata[0].name
              port {
                number = 80
              }
            }
          }
        }

        path {
          path      = "/api"
          path_type = "Prefix"

          backend {
            service {
              name = kubernetes_service.api.metadata[0].name
              port {
                number = 80
              }
            }
          }
        }

        path {
          path      = "/app2"
          path_type = "Prefix"

          backend {
            service {
              name = kubernetes_service.app2.metadata[0].name
              port {
                number = 80
              }
            }
          }
        }
      }
    }
  }
}

# Host-based routing
resource "kubernetes_ingress_v1" "host_based" {
  metadata {
    name      = "host-based-ingress"
    namespace = kubernetes_namespace.ingress_demo.metadata[0].name
  }

  spec {
    ingress_class_name = "nginx"

    rule {
      host = "app1.local"

      http {
        path {
          path      = "/"
          path_type = "Prefix"

          backend {
            service {
              name = kubernetes_service.app1.metadata[0].name
              port {
                number = 80
              }
            }
          }
        }
      }
    }

    rule {
      host = "app2.local"

      http {
        path {
          path      = "/"
          path_type = "Prefix"

          backend {
            service {
              name = kubernetes_service.app2.metadata[0].name
              port {
                number = 80
              }
            }
          }
        }
      }
    }

    rule {
      host = "api.local"

      http {
        path {
          path      = "/"
          path_type = "Prefix"

          backend {
            service {
              name = kubernetes_service.api.metadata[0].name
              port {
                number = 80
              }
            }
          }
        }
      }
    }
  }
}
