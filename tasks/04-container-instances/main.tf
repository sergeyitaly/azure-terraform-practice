terraform {
  required_providers {
    docker = {
      source  = "kreuzwerker/docker"
      version = "~> 3.0"
    }
  }
}

provider "docker" {
  host = "ssh://pi@${var.raspberry_pi_ip}:22"
}

# Create a custom network (like ACI container group)
resource "docker_network" "app_network" {
  name   = "terraform-network"
  driver = "bridge"
}

# Create a volume for persistent data
resource "docker_volume" "app_data" {
  name = "terraform-data"
}

# Pull required images
resource "docker_image" "nginx" {
  name = "nginx:alpine"
}

resource "docker_image" "node" {
  name = "node:18-alpine"
}

resource "docker_image" "redis" {
  name = "redis:alpine"
}

# Web App Container (like ACI web container)
resource "docker_container" "webapp" {
  name  = "terraform-webapp"
  image = docker_image.nginx.image_id

  ports {
    internal = 80
    external = var.webapp_port
  }

  networks_advanced {
    name    = docker_network.app_network.name
    aliases = ["webapp"]
  }

  env = [
    "NGINX_HOST=localhost",
    "NGINX_PORT=80"
  ]

  restart = "unless-stopped"

  healthcheck {
    test         = ["CMD", "curl", "-f", "http://localhost/"]
    interval     = "30s"
    timeout      = "10s"
    retries      = 3
    start_period = "10s"
  }

  labels {
    label = "app"
    value = "terraform-practice"
  }

  labels {
    label = "component"
    value = "webapp"
  }
}

# API Container
resource "docker_container" "api" {
  name  = "terraform-api"
  image = docker_image.node.image_id

  command = ["sh", "-c", "npm install -g http-server && echo '{\"status\":\"ok\",\"service\":\"api\"}' > /app/api && http-server /app -p 3000"]

  ports {
    internal = 3000
    external = var.api_port
  }

  networks_advanced {
    name    = docker_network.app_network.name
    aliases = ["api"]
  }

  env = [
    "NODE_ENV=production",
    "REDIS_HOST=redis",
    "REDIS_PORT=6379"
  ]

  restart = "unless-stopped"

  working_dir = "/app"

  labels {
    label = "app"
    value = "terraform-practice"
  }

  labels {
    label = "component"
    value = "api"
  }

  depends_on = [docker_container.redis]
}

# Redis Container (backend service)
resource "docker_container" "redis" {
  name  = "terraform-redis"
  image = docker_image.redis.image_id

  # Only expose internally, not to host (like ACI private container)
  ports {
    internal = 6379
    external = var.expose_redis ? 6379 : null
  }

  networks_advanced {
    name    = docker_network.app_network.name
    aliases = ["redis"]
  }

  restart = "unless-stopped"

  volumes {
    volume_name    = docker_volume.app_data.name
    container_path = "/data"
  }

  command = ["redis-server", "--appendonly", "yes"]

  healthcheck {
    test         = ["CMD", "redis-cli", "ping"]
    interval     = "30s"
    timeout      = "10s"
    retries      = 3
    start_period = "5s"
  }

  labels {
    label = "app"
    value = "terraform-practice"
  }

  labels {
    label = "component"
    value = "redis"
  }
}

# Utility container (runs once, like ACI init container)
resource "docker_container" "init" {
  name  = "terraform-init"
  image = docker_image.redis.image_id

  command = ["sh", "-c", "redis-cli -h redis SET init_timestamp '${timestamp()}' && echo 'Initialization complete'"]

  networks_advanced {
    name = docker_network.app_network.name
  }

  must_run = false
  start    = true

  depends_on = [docker_container.redis]

  labels {
    label = "app"
    value = "terraform-practice"
  }

  labels {
    label = "component"
    value = "init"
  }
}
