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

# Use local images without pulling (assumes they're already on the Pi)
resource "docker_image" "nginx" {
  name         = "nginx:alpine"
  keep_locally = true
  force_remove = true
}

resource "docker_image" "node" {
  name         = "node:18-alpine"
  keep_locally = true
  force_remove = true
}

resource "docker_image" "redis" {
  name         = "redis:alpine"
  keep_locally = true
  force_remove = true
}

# Web App Container (like ACI web container)
resource "docker_container" "webapp" {
  name  = "terraform-webapp"
  image = docker_image.nginx.image_id

  cpu_shares  = 256
  memory      = 128 * 1024 * 1024
  memory_swap = 256 * 1024 * 1024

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

  working_dir = "/usr/share/nginx/html"

  healthcheck {
    test         = ["CMD", "curl", "-f", "http://localhost/"]
    interval     = "30s"
    timeout      = "20s"
    retries      = 3
    start_period = "30s"
  }

  labels {
    label = "app"
    value = "terraform-practice"
  }

  labels {
    label = "component"
    value = "webapp"
  }

  labels {
    label = "managed-by"
    value = "terraform"
  }
}

# API Container - Use a simple HTTP server
resource "docker_container" "api" {
  name  = "terraform-api"
  image = "python:3.9-alpine"

  command = [
    "python",
    "-m",
    "http.server",
    "3000",
    "--directory",
    "/app"
  ]

  cpu_shares  = 256
  memory      = 64 * 1024 * 1024
  memory_swap = 128 * 1024 * 1024

  ports {
    internal = 3000
    external = var.api_port
  }

  networks_advanced {
    name    = docker_network.app_network.name
    aliases = ["api"]
  }

  env = [
    "PYTHONUNBUFFERED=1"
  ]

  restart = "unless-stopped"

  working_dir = "/app"

  # Create app directory and add a simple JSON file
  provisioner "local-exec" {
    command = <<-EOT
      ssh pi@${var.raspberry_pi_ip} "docker exec terraform-api mkdir -p /app" 2>/dev/null || true
      ssh pi@${var.raspberry_pi_ip} "echo '{\"status\":\"ok\",\"service\":\"api\",\"timestamp\":\"$(date)\"}' > /tmp/api.json"
      ssh pi@${var.raspberry_pi_ip} "docker cp /tmp/api.json terraform-api:/app/api.json"
    EOT
  }

  healthcheck {
    test         = ["CMD", "wget", "--quiet", "--tries=1", "--spider", "http://localhost:3000/api.json"]
    interval     = "30s"
    timeout      = "20s"
    retries      = 3
    start_period = "30s"
  }

  labels {
    label = "app"
    value = "terraform-practice"
  }

  labels {
    label = "component"
    value = "api"
  }
}

# Redis Container - use minimal Alpine version
resource "docker_container" "redis" {
  name  = "terraform-redis"
  image = docker_image.redis.image_id

  cpu_shares  = 128
  memory      = 64 * 1024 * 1024
  memory_swap = 128 * 1024 * 1024

  ports {
    internal = 6379
    external = var.expose_redis ? 32770 : 0 # 0 means not exposed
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

  command = ["redis-server", "--appendonly", "yes", "--save", "900 1"]

  healthcheck {
    test         = ["CMD", "redis-cli", "ping"]
    interval     = "30s"
    timeout      = "20s"
    retries      = 3
    start_period = "30s"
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