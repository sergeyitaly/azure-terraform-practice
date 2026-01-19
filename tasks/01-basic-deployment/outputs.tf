output "namespace" {
  description = "The namespace where resources are deployed"
  value       = kubernetes_namespace.task01.metadata[0].name
}

output "deployment_name" {
  description = "Name of the deployment"
  value       = kubernetes_deployment.nginx.metadata[0].name
}

output "service_url" {
  description = "URL to access the application"
  value       = "http://${var.raspberry_pi_ip}:${var.node_port}"
}

output "kubectl_commands" {
  description = "Useful kubectl commands"
  value       = <<-EOT
    # Check pods:
    kubectl get pods -n ${kubernetes_namespace.task01.metadata[0].name}

    # Check service:
    kubectl get svc -n ${kubernetes_namespace.task01.metadata[0].name}

    # View logs:
    kubectl logs -n ${kubernetes_namespace.task01.metadata[0].name} -l app=nginx
  EOT
}
