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

# Generate random password
resource "random_password" "db_password" {
  length  = 16
  special = false
}

# Namespace
resource "kubernetes_namespace" "multi_tier" {
  metadata {
    name = "multi-tier"
    labels = {
      task = "09"
    }
  }
}

# ============================================
# Database Tier (PostgreSQL)
# ============================================

resource "kubernetes_persistent_volume" "postgres" {
  metadata {
    name = "postgres-pv-multi"
  }

  spec {
    capacity = {
      storage = "1Gi"
    }
    access_modes       = ["ReadWriteOnce"]
    storage_class_name = "manual"

    persistent_volume_source {
      host_path {
        path = "/opt/k8s-storage/multi-tier/postgres"
        type = "DirectoryOrCreate"
      }
    }
  }
}

resource "kubernetes_persistent_volume_claim" "postgres" {
  metadata {
    name      = "postgres-pvc"
    namespace = kubernetes_namespace.multi_tier.metadata[0].name
  }

  spec {
    access_modes       = ["ReadWriteOnce"]
    storage_class_name = "manual"

    resources {
      requests = {
        storage = "1Gi"
      }
    }
    volume_name = kubernetes_persistent_volume.postgres.metadata[0].name
  }
}

resource "kubernetes_secret" "db_credentials" {
  metadata {
    name      = "db-credentials"
    namespace = kubernetes_namespace.multi_tier.metadata[0].name
  }

  data = {
    POSTGRES_USER     = base64encode(var.db_user)
    POSTGRES_PASSWORD = base64encode(random_password.db_password.result)
    POSTGRES_DB       = base64encode(var.db_name)
  }
}

resource "kubernetes_config_map" "db_init" {
  metadata {
    name      = "db-init"
    namespace = kubernetes_namespace.multi_tier.metadata[0].name
  }

  data = {
    "init.sql" = <<-EOT
      CREATE TABLE IF NOT EXISTS users (
        id SERIAL PRIMARY KEY,
        name VARCHAR(100) NOT NULL,
        email VARCHAR(100) UNIQUE NOT NULL,
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
      );

      INSERT INTO users (name, email) VALUES
        ('Demo User', 'demo@example.com'),
        ('Test User', 'test@example.com')
      ON CONFLICT (email) DO NOTHING;

      CREATE TABLE IF NOT EXISTS cache_stats (
        id SERIAL PRIMARY KEY,
        hits INTEGER DEFAULT 0,
        misses INTEGER DEFAULT 0,
        updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
      );
    EOT
  }
}

resource "kubernetes_deployment" "postgres" {
  metadata {
    name      = "postgres"
    namespace = kubernetes_namespace.multi_tier.metadata[0].name
  }

  spec {
    replicas = 1

    selector {
      match_labels = {
        app  = "postgres"
        tier = "database"
      }
    }

    template {
      metadata {
        labels = {
          app  = "postgres"
          tier = "database"
        }
      }

      spec {
        container {
          name  = "postgres"
          image = "postgres:15-alpine"

          port {
            container_port = 5432
          }

          env_from {
            secret_ref {
              name = kubernetes_secret.db_credentials.metadata[0].name
            }
          }

          env {
            name  = "PGDATA"
            value = "/var/lib/postgresql/data/pgdata"
          }

          volume_mount {
            name       = "data"
            mount_path = "/var/lib/postgresql/data"
          }

          volume_mount {
            name       = "init"
            mount_path = "/docker-entrypoint-initdb.d"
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

          readiness_probe {
            exec {
              command = ["pg_isready", "-U", var.db_user]
            }
            initial_delay_seconds = 10
            period_seconds        = 5
          }

          liveness_probe {
            exec {
              command = ["pg_isready", "-U", var.db_user]
            }
            initial_delay_seconds = 30
            period_seconds        = 10
          }
        }

        volume {
          name = "data"
          persistent_volume_claim {
            claim_name = kubernetes_persistent_volume_claim.postgres.metadata[0].name
          }
        }

        volume {
          name = "init"
          config_map {
            name = kubernetes_config_map.db_init.metadata[0].name
          }
        }
      }
    }
  }
}

resource "kubernetes_service" "postgres" {
  metadata {
    name      = "postgres"
    namespace = kubernetes_namespace.multi_tier.metadata[0].name
  }

  spec {
    selector = {
      app  = "postgres"
      tier = "database"
    }

    port {
      port        = 5432
      target_port = 5432
    }

    type = "ClusterIP"
  }
}

# ============================================
# Cache Tier (Redis)
# ============================================

resource "kubernetes_deployment" "redis" {
  metadata {
    name      = "redis"
    namespace = kubernetes_namespace.multi_tier.metadata[0].name
  }

  spec {
    replicas = 1

    selector {
      match_labels = {
        app  = "redis"
        tier = "cache"
      }
    }

    template {
      metadata {
        labels = {
          app  = "redis"
          tier = "cache"
        }
      }

      spec {
        container {
          name  = "redis"
          image = "redis:7-alpine"

          port {
            container_port = 6379
          }

          command = ["redis-server", "--maxmemory", "64mb", "--maxmemory-policy", "allkeys-lru"]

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

          readiness_probe {
            exec {
              command = ["redis-cli", "ping"]
            }
            initial_delay_seconds = 5
            period_seconds        = 5
          }

          liveness_probe {
            exec {
              command = ["redis-cli", "ping"]
            }
            initial_delay_seconds = 15
            period_seconds        = 10
          }
        }
      }
    }
  }
}

resource "kubernetes_service" "redis" {
  metadata {
    name      = "redis"
    namespace = kubernetes_namespace.multi_tier.metadata[0].name
  }

  spec {
    selector = {
      app  = "redis"
      tier = "cache"
    }

    port {
      port        = 6379
      target_port = 6379
    }

    type = "ClusterIP"
  }
}

# ============================================
# Backend API Tier
# ============================================

resource "kubernetes_config_map" "backend_config" {
  metadata {
    name      = "backend-config"
    namespace = kubernetes_namespace.multi_tier.metadata[0].name
  }

  data = {
    DB_HOST    = "postgres"
    DB_PORT    = "5432"
    REDIS_HOST = "redis"
    REDIS_PORT = "6379"
    NODE_ENV   = "production"
  }
}

resource "kubernetes_deployment" "backend" {
  metadata {
    name      = "backend"
    namespace = kubernetes_namespace.multi_tier.metadata[0].name
  }

  spec {
    replicas = var.backend_replicas

    selector {
      match_labels = {
        app  = "backend"
        tier = "api"
      }
    }

    template {
      metadata {
        labels = {
          app  = "backend"
          tier = "api"
        }
      }

      spec {
        container {
          name  = "api"
          image = "node:18-alpine"

          port {
            container_port = 3000
          }

          command = ["sh", "-c"]
          args = [<<-EOT
            npm install express pg redis && node -e "
            const express = require('express');
            const app = express();
            app.use(express.json());

            app.get('/health', (req, res) => res.json({status: 'healthy', timestamp: new Date()}));

            app.get('/api/status', (req, res) => res.json({
              service: 'backend-api',
              version: '1.0.0',
              database: 'postgres',
              cache: 'redis'
            }));

            app.get('/api/users', async (req, res) => {
              try {
                const { Pool } = require('pg');
                const pool = new Pool({
                  host: process.env.DB_HOST,
                  user: process.env.DB_USER,
                  password: process.env.DB_PASSWORD,
                  database: process.env.DB_NAME,
                  port: 5432
                });
                const result = await pool.query('SELECT * FROM users');
                res.json(result.rows);
              } catch(e) {
                res.status(500).json({error: e.message});
              }
            });

            app.post('/api/users', async (req, res) => {
              try {
                const { Pool } = require('pg');
                const pool = new Pool({
                  host: process.env.DB_HOST,
                  user: process.env.DB_USER,
                  password: process.env.DB_PASSWORD,
                  database: process.env.DB_NAME,
                  port: 5432
                });
                const { name, email } = req.body;
                const result = await pool.query('INSERT INTO users (name, email) VALUES (\$1, \$2) RETURNING *', [name, email]);
                res.json(result.rows[0]);
              } catch(e) {
                res.status(500).json({error: e.message});
              }
            });

            app.get('/api/cache/stats', async (req, res) => {
              try {
                const redis = require('redis');
                const client = redis.createClient({url: 'redis://redis:6379'});
                await client.connect();
                const info = await client.info('stats');
                res.json({redis: 'connected', stats: info});
              } catch(e) {
                res.status(500).json({error: e.message});
              }
            });

            app.listen(3000, () => console.log('API running on port 3000'));
            "
          EOT
          ]

          env_from {
            config_map_ref {
              name = kubernetes_config_map.backend_config.metadata[0].name
            }
          }

          env {
            name = "DB_USER"
            value_from {
              secret_key_ref {
                name = kubernetes_secret.db_credentials.metadata[0].name
                key  = "POSTGRES_USER"
              }
            }
          }

          env {
            name = "DB_PASSWORD"
            value_from {
              secret_key_ref {
                name = kubernetes_secret.db_credentials.metadata[0].name
                key  = "POSTGRES_PASSWORD"
              }
            }
          }

          env {
            name = "DB_NAME"
            value_from {
              secret_key_ref {
                name = kubernetes_secret.db_credentials.metadata[0].name
                key  = "POSTGRES_DB"
              }
            }
          }

          resources {
            limits = {
              cpu    = "300m"
              memory = "256Mi"
            }
            requests = {
              cpu    = "100m"
              memory = "128Mi"
            }
          }

          readiness_probe {
            http_get {
              path = "/health"
              port = 3000
            }
            initial_delay_seconds = 30
            period_seconds        = 10
          }

          liveness_probe {
            http_get {
              path = "/health"
              port = 3000
            }
            initial_delay_seconds = 60
            period_seconds        = 15
          }
        }
      }
    }
  }

  depends_on = [
    kubernetes_deployment.postgres,
    kubernetes_deployment.redis
  ]
}

resource "kubernetes_service" "backend" {
  metadata {
    name      = "backend"
    namespace = kubernetes_namespace.multi_tier.metadata[0].name
  }

  spec {
    selector = {
      app  = "backend"
      tier = "api"
    }

    port {
      port        = 3000
      target_port = 3000
      node_port   = var.backend_port
    }

    type = "NodePort"
  }
}

# ============================================
# Frontend Tier
# ============================================

resource "kubernetes_config_map" "frontend_config" {
  metadata {
    name      = "frontend-config"
    namespace = kubernetes_namespace.multi_tier.metadata[0].name
  }

  data = {
    "index.html" = <<-EOT
      <!DOCTYPE html>
      <html>
      <head>
          <title>Multi-Tier App</title>
          <style>
              body { font-family: Arial, sans-serif; margin: 40px; background: #f5f5f5; }
              .container { max-width: 800px; margin: 0 auto; background: white; padding: 20px; border-radius: 8px; box-shadow: 0 2px 4px rgba(0,0,0,0.1); }
              h1 { color: #333; }
              .status { padding: 10px; margin: 10px 0; border-radius: 4px; }
              .healthy { background: #d4edda; color: #155724; }
              .error { background: #f8d7da; color: #721c24; }
              button { padding: 10px 20px; margin: 5px; cursor: pointer; }
              #users { margin-top: 20px; }
              table { width: 100%; border-collapse: collapse; }
              th, td { padding: 10px; border: 1px solid #ddd; text-align: left; }
              th { background: #f0f0f0; }
          </style>
      </head>
      <body>
          <div class="container">
              <h1>Multi-Tier Application</h1>
              <p>Frontend → Backend API → PostgreSQL + Redis</p>

              <h2>API Status</h2>
              <div id="status" class="status">Loading...</div>

              <h2>Actions</h2>
              <button onclick="fetchUsers()">Fetch Users</button>
              <button onclick="checkHealth()">Health Check</button>
              <button onclick="checkCache()">Cache Stats</button>

              <div id="users"></div>
              <div id="output"></div>
          </div>

          <script>
              const API_URL = 'http://' + window.location.hostname + ':${var.backend_port}';

              async function checkHealth() {
                  try {
                      const res = await fetch(API_URL + '/health');
                      const data = await res.json();
                      document.getElementById('status').className = 'status healthy';
                      document.getElementById('status').innerHTML = 'Status: ' + data.status + ' at ' + data.timestamp;
                  } catch(e) {
                      document.getElementById('status').className = 'status error';
                      document.getElementById('status').innerHTML = 'Error: ' + e.message;
                  }
              }

              async function fetchUsers() {
                  try {
                      const res = await fetch(API_URL + '/api/users');
                      const users = await res.json();
                      let html = '<h3>Users</h3><table><tr><th>ID</th><th>Name</th><th>Email</th><th>Created</th></tr>';
                      users.forEach(u => {
                          html += '<tr><td>' + u.id + '</td><td>' + u.name + '</td><td>' + u.email + '</td><td>' + u.created_at + '</td></tr>';
                      });
                      html += '</table>';
                      document.getElementById('users').innerHTML = html;
                  } catch(e) {
                      document.getElementById('users').innerHTML = '<p class="error">Error: ' + e.message + '</p>';
                  }
              }

              async function checkCache() {
                  try {
                      const res = await fetch(API_URL + '/api/cache/stats');
                      const data = await res.json();
                      document.getElementById('output').innerHTML = '<h3>Cache Stats</h3><pre>' + JSON.stringify(data, null, 2) + '</pre>';
                  } catch(e) {
                      document.getElementById('output').innerHTML = '<p class="error">Error: ' + e.message + '</p>';
                  }
              }

              // Initial health check
              checkHealth();
          </script>
      </body>
      </html>
    EOT
  }
}

resource "kubernetes_deployment" "frontend" {
  metadata {
    name      = "frontend"
    namespace = kubernetes_namespace.multi_tier.metadata[0].name
  }

  spec {
    replicas = var.frontend_replicas

    selector {
      match_labels = {
        app  = "frontend"
        tier = "web"
      }
    }

    template {
      metadata {
        labels = {
          app  = "frontend"
          tier = "web"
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
              cpu    = "100m"
              memory = "64Mi"
            }
            requests = {
              cpu    = "50m"
              memory = "32Mi"
            }
          }

          readiness_probe {
            http_get {
              path = "/"
              port = 80
            }
            initial_delay_seconds = 5
            period_seconds        = 5
          }
        }

        volume {
          name = "html"
          config_map {
            name = kubernetes_config_map.frontend_config.metadata[0].name
          }
        }
      }
    }
  }
}

resource "kubernetes_service" "frontend" {
  metadata {
    name      = "frontend"
    namespace = kubernetes_namespace.multi_tier.metadata[0].name
  }

  spec {
    selector = {
      app  = "frontend"
      tier = "web"
    }

    port {
      port        = 80
      target_port = 80
      node_port   = var.frontend_port
    }

    type = "NodePort"
  }
}
