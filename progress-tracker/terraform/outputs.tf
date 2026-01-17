output "web_url" {
  description = "URL to access the progress tracker web UI"
  value       = "http://${var.raspberry_pi_ip}:${var.tracker_port}"
}

output "api_url" {
  description = "URL to access the progress tracker API"
  value       = "http://${var.raspberry_pi_ip}:${var.tracker_port}/api/progress"
}

output "cli_command" {
  description = "Command to run CLI on Raspberry Pi"
  value       = "terraform-progress"
}

output "deployment_info" {
  description = "Deployment information"
  value = {
    namespace  = kubernetes_namespace.progress_tracker.metadata[0].name
    deployment = kubernetes_deployment.progress_tracker.metadata[0].name
    service    = kubernetes_service.progress_tracker.metadata[0].name
  }
}
