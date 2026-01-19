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

# Generate random password for demo
resource "random_password" "db_password" {
  length  = 16
  special = false
}

# Namespace
resource "kubernetes_namespace" "config_demo" {
  metadata {
    name = "config-demo"
    labels = {
      task = "08"
    }
  }
}

# ============================================
# ConfigMaps
# ============================================

# ConfigMap with literal values (like Azure App Configuration)
resource "kubernetes_config_map" "app_config" {
  metadata {
    name      = "app-config"
    namespace = kubernetes_namespace.config_demo.metadata[0].name
  }

  data = {
    APP_NAME        = "MyTerraformApp"
    APP_ENVIRONMENT = var.environment
    APP_LOG_LEVEL   = var.log_level
    APP_PORT        = "8080"
    APP_DEBUG       = var.environment == "development" ? "true" : "false"
  }
}

# ConfigMap with file content
resource "kubernetes_config_map" "app_properties" {
  metadata {
    name      = "app-properties"
    namespace = kubernetes_namespace.config_demo.metadata[0].name
  }

  data = {
    "app.properties" = <<-EOT
      # Application Properties
      app.name=${var.app_name}
      app.environment=${var.environment}
      app.version=1.0.0

      # Database settings (non-sensitive)
      db.host=postgres.database.svc.cluster.local
      db.port=5432
      db.name=myapp
      db.pool.size=10

      # Feature flags
      feature.dark-mode=true
      feature.new-ui=false

      # Logging
      logging.level=INFO
      logging.format=json
    EOT

    "config.json" = jsonencode({
      application = {
        name        = var.app_name
        environment = var.environment
        version     = "1.0.0"
      }
      features = {
        darkMode = true
        newUI    = false
      }
      logging = {
        level  = var.log_level
        format = "json"
      }
    })
  }
}

# ConfigMap for nginx configuration
resource "kubernetes_config_map" "nginx_config" {
  metadata {
    name      = "nginx-config"
    namespace = kubernetes_namespace.config_demo.metadata[0].name
  }

  data = {
    "custom.conf" = <<-EOT
      server {
          listen 80;
          server_name localhost;

          location / {
              root   /usr/share/nginx/html;
              index  index.html;
          }

          location /status {
              stub_status on;
              access_log off;
          }

          location /health {
              return 200 'OK';
              add_header Content-Type text/plain;
          }
      }
    EOT

    "index.html" = <<-EOT
      <!DOCTYPE html>
      <html>
      <head>
          <title>${var.app_name}</title>
      </head>
      <body>
          <h1>${var.app_name}</h1>
          <p>Environment: ${var.environment}</p>
          <p>Configured via Terraform ConfigMap</p>
      </body>
      </html>
    EOT
  }
}

# ============================================
# Secrets (like Azure Key Vault secrets)
# ============================================

resource "kubernetes_secret" "db_credentials" {
  metadata {
    name      = "db-credentials"
    namespace = kubernetes_namespace.config_demo.metadata[0].name
  }

  type = "Opaque"

  data = {
    username = base64encode(var.db_username)
    password = base64encode(random_password.db_password.result)
    host     = base64encode("postgres.database.svc.cluster.local")
    port     = base64encode("5432")
  }
}

resource "kubernetes_secret" "api_keys" {
  metadata {
    name      = "api-keys"
    namespace = kubernetes_namespace.config_demo.metadata[0].name
  }

  type = "Opaque"

  data = {
    stripe-api-key   = base64encode("sk_test_demo123456")
    sendgrid-api-key = base64encode("SG.demo-key-12345")
    jwt-secret       = base64encode("super-secret-jwt-key-for-demo")
  }
}

# TLS Secret example
resource "kubernetes_secret" "tls_cert" {
  metadata {
    name      = "demo-tls"
    namespace = kubernetes_namespace.config_demo.metadata[0].name
  }

  type = "kubernetes.io/tls"

  data = {
    # Self-signed demo certificate (DO NOT use in production)
    "tls.crt" = base64encode(<<-EOT
      -----BEGIN CERTIFICATE-----
      MIICpDCCAYwCCQDU+pQ4P1gKmjANBgkqhkiG9w0BAQsFADAUMRIwEAYDVQQDDAls
      b2NhbGhvc3QwHhcNMjMwMTAxMDAwMDAwWhcNMjQwMTAxMDAwMDAwWjAUMRIwEAYD
      VQQDDAlsb2NhbGhvc3QwggEiMA0GCSqGSIb3DQEBAQUAA4IBDwAwggEKAoIBAQC7
      DEMO_CERTIFICATE_PLACEHOLDER
      -----END CERTIFICATE-----
    EOT
    )
    "tls.key" = base64encode(<<-EOT
      -----BEGIN PRIVATE KEY-----
      MIIEvgIBADANBgkqhkiG9w0BAQEFAASCBKgwggSkAgEAAoIBAQC7
      DEMO_KEY_PLACEHOLDER
      -----END PRIVATE KEY-----
    EOT
    )
  }
}

# ============================================
# Demo Applications
# ============================================

# App using environment variables from ConfigMap and Secret
resource "kubernetes_deployment" "env_demo" {
  metadata {
    name      = "env-demo"
    namespace = kubernetes_namespace.config_demo.metadata[0].name
  }

  # Pi4 4GB: Allow time for image pull
  timeouts {
    create = "5m"
    update = "5m"
  }

  spec {
    replicas = 1

    selector {
      match_labels = {
        app = "env-demo"
      }
    }

    template {
      metadata {
        labels = {
          app = "env-demo"
        }
      }

      spec {
        container {
          name  = "app"
          image = "busybox:latest"

          command = ["sh", "-c"]
          args = [
            "while true; do echo '=== Environment Variables ==='; env | grep -E '^(APP_|DB_)' | sort; sleep 60; done"
          ]

          # All ConfigMap values as env vars
          env_from {
            config_map_ref {
              name = kubernetes_config_map.app_config.metadata[0].name
            }
          }

          # Individual Secret values as env vars
          env {
            name = "DB_USERNAME"
            value_from {
              secret_key_ref {
                name = kubernetes_secret.db_credentials.metadata[0].name
                key  = "username"
              }
            }
          }

          env {
            name = "DB_PASSWORD"
            value_from {
              secret_key_ref {
                name = kubernetes_secret.db_credentials.metadata[0].name
                key  = "password"
              }
            }
          }

          resources {
            limits = {
              cpu    = "50m"
              memory = "32Mi"
            }
          }
        }
      }
    }
  }
}

# App using mounted files from ConfigMap and Secret
resource "kubernetes_deployment" "file_demo" {
  metadata {
    name      = "file-demo"
    namespace = kubernetes_namespace.config_demo.metadata[0].name
  }

  # Pi4 4GB: Allow time for image pull
  timeouts {
    create = "5m"
    update = "5m"
  }

  spec {
    replicas = 1

    selector {
      match_labels = {
        app = "file-demo"
      }
    }

    template {
      metadata {
        labels = {
          app = "file-demo"
        }
      }

      spec {
        container {
          name  = "app"
          image = "busybox:latest"

          command = ["sh", "-c"]
          args = [
            "while true; do echo '=== Config File ==='; cat /config/app.properties; echo; echo '=== Secrets Directory ==='; ls -la /secrets/; sleep 60; done"
          ]

          volume_mount {
            name       = "config-volume"
            mount_path = "/config"
            read_only  = true
          }

          volume_mount {
            name       = "secret-volume"
            mount_path = "/secrets"
            read_only  = true
          }

          resources {
            limits = {
              cpu    = "50m"
              memory = "32Mi"
            }
          }
        }

        volume {
          name = "config-volume"
          config_map {
            name = kubernetes_config_map.app_properties.metadata[0].name
          }
        }

        volume {
          name = "secret-volume"
          secret {
            secret_name = kubernetes_secret.db_credentials.metadata[0].name
            items {
              key  = "password"
              path = "db-password"
            }
            items {
              key  = "username"
              path = "db-username"
            }
          }
        }
      }
    }
  }
}

# Nginx with custom configuration
resource "kubernetes_deployment" "nginx_demo" {
  metadata {
    name      = "nginx-demo"
    namespace = kubernetes_namespace.config_demo.metadata[0].name
  }

  # Pi4 4GB: Allow time for image pull
  timeouts {
    create = "5m"
    update = "5m"
  }

  spec {
    replicas = 1

    selector {
      match_labels = {
        app = "nginx-demo"
      }
    }

    template {
      metadata {
        labels = {
          app = "nginx-demo"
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
            name       = "nginx-config"
            mount_path = "/etc/nginx/conf.d"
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

        volume {
          name = "nginx-config"
          config_map {
            name = kubernetes_config_map.nginx_config.metadata[0].name
            items {
              key  = "custom.conf"
              path = "custom.conf"
            }
          }
        }

        volume {
          name = "html"
          config_map {
            name = kubernetes_config_map.nginx_config.metadata[0].name
            items {
              key  = "index.html"
              path = "index.html"
            }
          }
        }
      }
    }
  }
}

resource "kubernetes_service" "nginx_demo" {
  metadata {
    name      = "nginx-demo"
    namespace = kubernetes_namespace.config_demo.metadata[0].name
  }

  spec {
    selector = {
      app = "nginx-demo"
    }

    port {
      port        = 80
      target_port = 80
      node_port   = var.nginx_node_port
    }

    type = "NodePort"
  }
}
