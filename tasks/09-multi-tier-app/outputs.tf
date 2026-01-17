output "frontend_url" {
  description = "URL to access the frontend"
  value       = "http://${var.raspberry_pi_ip}:${var.frontend_port}"
}

output "backend_url" {
  description = "URL to access the backend API"
  value       = "http://${var.raspberry_pi_ip}:${var.backend_port}"
}

output "api_endpoints" {
  description = "Backend API endpoints"
  value = {
    health = "http://${var.raspberry_pi_ip}:${var.backend_port}/health"
    status = "http://${var.raspberry_pi_ip}:${var.backend_port}/api/status"
    users  = "http://${var.raspberry_pi_ip}:${var.backend_port}/api/users"
    cache  = "http://${var.raspberry_pi_ip}:${var.backend_port}/api/cache/stats"
  }
}

output "db_password" {
  description = "Generated database password"
  value       = random_password.db_password.result
  sensitive   = true
}

output "verification_commands" {
  description = "Commands to verify the deployment"
  value = <<-EOT
    # Check all pods:
    kubectl get pods -n multi-tier

    # Access frontend:
    open http://${var.raspberry_pi_ip}:${var.frontend_port}

    # Test API:
    curl http://${var.raspberry_pi_ip}:${var.backend_port}/health
    curl http://${var.raspberry_pi_ip}:${var.backend_port}/api/users

    # Create a user:
    curl -X POST http://${var.raspberry_pi_ip}:${var.backend_port}/api/users \
      -H "Content-Type: application/json" \
      -d '{"name":"New User","email":"new@example.com"}'
  EOT
}
