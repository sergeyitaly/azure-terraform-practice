output "prometheus_url" {
  description = "URL to access Prometheus"
  value       = "http://${var.raspberry_pi_ip}:${var.prometheus_node_port}"
}

output "grafana_url" {
  description = "URL to access Grafana"
  value       = "http://${var.raspberry_pi_ip}:${var.grafana_node_port}"
}

output "grafana_credentials" {
  description = "Grafana login credentials"
  value       = "Username: admin, Password: ${var.grafana_admin_password}"
  sensitive   = true
}

output "verification_commands" {
  description = "Commands to verify the deployment"
  value       = <<-EOT
    # Check pods:
    kubectl get pods -n monitoring

    # Check Prometheus targets:
    curl -s http://${var.raspberry_pi_ip}:${var.prometheus_node_port}/api/v1/targets | jq '.data.activeTargets | length'

    # Check Grafana health:
    curl -s http://${var.raspberry_pi_ip}:${var.grafana_node_port}/api/health
  EOT
}
