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

resource "random_password" "db_password" {
  length  = 16
  special = false
}

resource "kubernetes_namespace" "multi_tier" {
  metadata {
    name = "multi-tier"
    labels = {
      task = "09"
    }
  }
}

module "database" {
  source = "./modules/database"

  namespace   = kubernetes_namespace.multi_tier.metadata[0].name
  db_password = random_password.db_password.result
  db_user     = var.db_user
  db_name     = var.db_name
}

module "cache" {
  source = "./modules/cache"

  namespace = kubernetes_namespace.multi_tier.metadata[0].name
}

module "backend" {
  source = "./modules/backend"

  namespace  = kubernetes_namespace.multi_tier.metadata[0].name
  node_port  = var.backend_port
  replicas   = var.backend_replicas
  db_host    = module.database.service_name
  redis_host = module.cache.service_name

  environment_variables = {
    DB_USER     = var.db_user
    DB_PASSWORD = random_password.db_password.result
    DB_NAME     = var.db_name
    PORT        = "3000"
  }

  depends_on = [
    module.database,
    module.cache
  ]
}

module "frontend" {
  source = "./modules/frontend"

  namespace = kubernetes_namespace.multi_tier.metadata[0].name
  node_port = var.frontend_port
  replicas  = var.frontend_replicas

  index_html = templatefile("${path.module}/modules/frontend/templates/index.html.tftpl", {
    backend_port = var.backend_port
  })
}