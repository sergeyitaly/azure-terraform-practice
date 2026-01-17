output "webapp_url" {
  description = "URL to access the web application"
  value       = "http://${var.raspberry_pi_ip}:${var.webapp_port}"
}

output "api_url" {
  description = "URL to access the API"
  value       = "http://${var.raspberry_pi_ip}:${var.api_port}"
}

output "network_name" {
  description = "Docker network name"
  value       = docker_network.app_network.name
}

output "container_ids" {
  description = "Container IDs"
  value = {
    webapp = docker_container.webapp.id
    api    = docker_container.api.id
    redis  = docker_container.redis.id
  }
}

output "verification_commands" {
  description = "Commands to verify the deployment"
  value = <<-EOT
    # SSH to Pi and check containers:
    ssh pi@${var.raspberry_pi_ip} "docker ps"

    # Check logs:
    ssh pi@${var.raspberry_pi_ip} "docker logs terraform-webapp"

    # Test webapp:
    curl http://${var.raspberry_pi_ip}:${var.webapp_port}

    # Test API:
    curl http://${var.raspberry_pi_ip}:${var.api_port}/api
  EOT
}
