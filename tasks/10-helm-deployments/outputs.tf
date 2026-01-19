output "nginx_url" {
  description = "URL to access Nginx"
  value       = "http://192.168.1.17:30888"
}

output "redis_connection" {
  description = "Redis connection details"
  value = {
    host     = "192.168.1.17"
    port     = 30637
    password = random_password.redis_password.result
  }
  sensitive = true # Це чутливі дані
}

output "namespaces_created" {
  description = "Namespaces created in this task"
  value = [
    kubernetes_namespace.k8s_demo.metadata[0].name,
    kubernetes_namespace.simple_apps.metadata[0].name
  ]
}

output "verification_commands" {
  description = "Commands to verify the deployment"
  value       = <<-EOT
    # Check all resources in Task 10 namespaces:
    kubectl get all -n simple-apps-10
    kubectl get all -n k8s-demo-10

    # Test Nginx:
    curl http://192.168.1.17:30888

    # Test Redis:
    kubectl exec -n simple-apps-10 deployment/redis -- redis-cli PING

    # View deployment info:
    kubectl get configmap deployment-info -n k8s-demo-10 -o jsonpath='{.data.task-10-info\.txt}'

    # Check RBAC:
    kubectl auth can-i get pods --as=system:serviceaccount:k8s-demo-10:demo-service-account -n k8s-demo-10
  EOT

  # Видаліть посилання на пароль Redis з команд
  # sensitive = false # не потрібно, оскільки пароль більше не в команді
}

# Додайте окремий чутливий вивід для пароля
output "redis_password" {
  description = "Redis password (sensitive)"
  value       = random_password.redis_password.result
  sensitive   = true
}