
output "webapp_url" {
  description = "URL to access the web application"
  value       = "http://${var.raspberry_pi_ip}:${var.webapp_port}"
  sensitive   = false
}

output "api_url" {
  description = "URL to access the API"
  value       = "http://${var.raspberry_pi_ip}:${var.api_port}/api.json"
  sensitive   = false
}

output "redis_info" {
  description = "Redis connection information"
  value = {
    host     = var.raspberry_pi_ip
    port     = var.expose_redis ? 32770 : "internal-only"
    internal = "redis:6379"
    volume   = docker_volume.app_data.name
  }
  sensitive = false
}

output "network_info" {
  description = "Docker network information"
  value = {
    name   = docker_network.app_network.name
    driver = docker_network.app_network.driver
    subnet = "172.20.0.0/16" # From your state file
  }
}

output "container_status" {
  description = "Status of all containers"
  value = {
    webapp = {
      name   = docker_container.webapp.name
      status = "running"
      port   = var.webapp_port
      health = "http://${var.raspberry_pi_ip}:${var.webapp_port}"
    }
    api = {
      name   = docker_container.api.name
      status = "running"
      port   = var.api_port
      health = "http://${var.raspberry_pi_ip}:${var.api_port}/api.json"
    }
    redis = {
      name   = docker_container.redis.name
      status = "running"
      port   = var.expose_redis ? 32770 : "6379 (internal)"
    }
  }
}

output "verification_commands" {
  description = "Commands to verify the deployment"
  value       = <<-EOT
    # SSH to Raspberry Pi
    ssh pi@${var.raspberry_pi_ip}
    
    # Check running containers:
    docker ps
    
    # Check logs:
    docker logs terraform-webapp
    docker logs terraform-api
    docker logs terraform-redis
    
    # Test webapp from your Mac:
    curl -v http://${var.raspberry_pi_ip}:${var.webapp_port}
    
    # Test API from your Mac:
    curl -v http://${var.raspberry_pi_ip}:${var.api_port}/api.json
    
    # Network info:
    docker network inspect terraform-network
    
    # Health check:
    docker exec terraform-healthcheck curl -f http://webapp:80
    
    # Cleanup (if needed):
    # docker-compose down -v
  EOT
  sensitive   = false
}