terraform {
  required_providers {
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.23"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "~> 2.11"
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

provider "helm" {
  kubernetes {
    config_path = var.kubeconfig_path
  }
}

# Generate random passwords
resource "random_password" "wordpress_password" {
  length  = 16
  special = false
}

resource "random_password" "mariadb_password" {
  length  = 16
  special = false
}

resource "random_password" "redis_password" {
  length  = 16
  special = false
}

# ============================================
# Namespaces
# ============================================

resource "kubernetes_namespace" "helm_demo" {
  metadata {
    name = "helm-demo"
    labels = {
      task = "10"
    }
  }
}

resource "kubernetes_namespace" "wordpress" {
  metadata {
    name = "wordpress"
    labels = {
      task       = "10"
      managed-by = "helm"
    }
  }
}

resource "kubernetes_namespace" "redis" {
  metadata {
    name = "redis"
    labels = {
      task       = "10"
      managed-by = "helm"
    }
  }
}

# ============================================
# WordPress (Bitnami Chart)
# ============================================

resource "helm_release" "wordpress" {
  name       = "wordpress"
  repository = "https://charts.bitnami.com/bitnami"
  chart      = "wordpress"
  version    = "18.0.0"
  namespace  = kubernetes_namespace.wordpress.metadata[0].name

  timeout = 600

  values = [
    <<-EOT
    wordpressUsername: ${var.wordpress_user}
    wordpressPassword: ${random_password.wordpress_password.result}
    wordpressEmail: ${var.wordpress_email}
    wordpressBlogName: "Terraform Homelab Blog"

    service:
      type: NodePort
      nodePorts:
        http: ${var.wordpress_port}

    persistence:
      enabled: true
      size: 2Gi
      storageClass: ""

    mariadb:
      enabled: true
      auth:
        rootPassword: ${random_password.mariadb_password.result}
        password: ${random_password.mariadb_password.result}
      primary:
        persistence:
          enabled: true
          size: 2Gi
          storageClass: ""
        resources:
          limits:
            cpu: 500m
            memory: 512Mi
          requests:
            cpu: 100m
            memory: 256Mi

    resources:
      limits:
        cpu: 500m
        memory: 512Mi
      requests:
        cpu: 100m
        memory: 256Mi

    livenessProbe:
      initialDelaySeconds: 120
      periodSeconds: 10
      timeoutSeconds: 5
      failureThreshold: 6

    readinessProbe:
      initialDelaySeconds: 30
      periodSeconds: 10
      timeoutSeconds: 5
      failureThreshold: 6
    EOT
  ]

  set {
    name  = "wordpressSkipInstall"
    value = "false"
  }
}

# ============================================
# Redis (Bitnami Chart)
# ============================================

resource "helm_release" "redis" {
  name       = "redis"
  repository = "https://charts.bitnami.com/bitnami"
  chart      = "redis"
  version    = "18.0.0"
  namespace  = kubernetes_namespace.redis.metadata[0].name

  timeout = 300

  values = [
    <<-EOT
    architecture: replication

    auth:
      enabled: true
      password: ${random_password.redis_password.result}

    master:
      count: 1
      persistence:
        enabled: true
        size: 1Gi
        storageClass: ""
      resources:
        limits:
          cpu: 250m
          memory: 256Mi
        requests:
          cpu: 50m
          memory: 128Mi
      service:
        type: NodePort
        nodePorts:
          redis: ${var.redis_port}

    replica:
      replicaCount: ${var.redis_replicas}
      persistence:
        enabled: true
        size: 1Gi
        storageClass: ""
      resources:
        limits:
          cpu: 250m
          memory: 256Mi
        requests:
          cpu: 50m
          memory: 128Mi

    metrics:
      enabled: true
      resources:
        limits:
          cpu: 100m
          memory: 64Mi
    EOT
  ]
}

# ============================================
# NGINX (Simple Helm Release)
# ============================================

resource "helm_release" "nginx" {
  name       = "nginx"
  repository = "https://charts.bitnami.com/bitnami"
  chart      = "nginx"
  version    = "15.0.0"
  namespace  = kubernetes_namespace.helm_demo.metadata[0].name

  timeout = 300

  set {
    name  = "service.type"
    value = "NodePort"
  }

  set {
    name  = "service.nodePorts.http"
    value = var.nginx_port
  }

  set {
    name  = "replicaCount"
    value = "2"
  }

  set {
    name  = "resources.limits.cpu"
    value = "100m"
  }

  set {
    name  = "resources.limits.memory"
    value = "128Mi"
  }

  set {
    name  = "resources.requests.cpu"
    value = "50m"
  }

  set {
    name  = "resources.requests.memory"
    value = "64Mi"
  }
}

# ============================================
# phpMyAdmin (optional - for WordPress DB management)
# ============================================

resource "helm_release" "phpmyadmin" {
  count = var.deploy_phpmyadmin ? 1 : 0

  name       = "phpmyadmin"
  repository = "https://charts.bitnami.com/bitnami"
  chart      = "phpmyadmin"
  version    = "13.0.0"
  namespace  = kubernetes_namespace.wordpress.metadata[0].name

  timeout = 300

  values = [
    <<-EOT
    db:
      host: wordpress-mariadb
      port: 3306

    service:
      type: NodePort
      nodePorts:
        http: ${var.phpmyadmin_port}

    resources:
      limits:
        cpu: 200m
        memory: 256Mi
      requests:
        cpu: 50m
        memory: 128Mi
    EOT
  ]

  depends_on = [helm_release.wordpress]
}

# ============================================
# Custom ConfigMap for Helm values reference
# ============================================

resource "kubernetes_config_map" "helm_values_reference" {
  metadata {
    name      = "helm-values-reference"
    namespace = kubernetes_namespace.helm_demo.metadata[0].name
  }

  data = {
    "wordpress-access.txt" = <<-EOT
      WordPress Admin URL: http://${var.raspberry_pi_ip}:${var.wordpress_port}/wp-admin
      Username: ${var.wordpress_user}
      Password: ${random_password.wordpress_password.result}

      Database (MariaDB):
      Host: wordpress-mariadb
      Root Password: ${random_password.mariadb_password.result}
    EOT

    "redis-access.txt" = <<-EOT
      Redis Master: redis-master.redis.svc.cluster.local:6379
      Redis Password: ${random_password.redis_password.result}

      Connect:
      redis-cli -h ${var.raspberry_pi_ip} -p ${var.redis_port} -a ${random_password.redis_password.result}
    EOT

    "helm-commands.txt" = <<-EOT
      # List all releases
      helm list -A

      # Get release status
      helm status wordpress -n wordpress

      # Get release values
      helm get values wordpress -n wordpress

      # Upgrade release
      helm upgrade wordpress bitnami/wordpress -n wordpress --reuse-values --set replicaCount=2

      # Rollback
      helm rollback wordpress 1 -n wordpress

      # Uninstall
      helm uninstall wordpress -n wordpress
    EOT
  }
}
