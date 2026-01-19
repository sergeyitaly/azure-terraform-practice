output "configmaps" {
  description = "ConfigMaps created"
  value = [
    kubernetes_config_map.app_config.metadata[0].name,
    kubernetes_config_map.app_properties.metadata[0].name,
    kubernetes_config_map.nginx_config.metadata[0].name,
  ]
}

output "secrets" {
  description = "Secrets created"
  value = [
    kubernetes_secret.db_credentials.metadata[0].name,
    kubernetes_secret.api_keys.metadata[0].name,
  ]
}

output "db_password" {
  description = "Generated database password"
  value       = random_password.db_password.result
  sensitive   = true
}

output "nginx_url" {
  description = "URL to access nginx demo"
  value       = "http://${var.raspberry_pi_ip}:${var.nginx_node_port}"
}

output "verification_commands" {
  description = "Commands to verify configuration"
  value       = <<-EOT
    # Check env vars in pod:
    kubectl exec -n config-demo deploy/env-demo -- env | grep -E '^(APP_|DB_)'

    # Check mounted config file:
    kubectl exec -n config-demo deploy/file-demo -- cat /config/app.properties

    # Check mounted secret:
    kubectl exec -n config-demo deploy/file-demo -- cat /secrets/db-password

    # Access nginx:
    curl http://${var.raspberry_pi_ip}:${var.nginx_node_port}/
    curl http://${var.raspberry_pi_ip}:${var.nginx_node_port}/status
  EOT
}
