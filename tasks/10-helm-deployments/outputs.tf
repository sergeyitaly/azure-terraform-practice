output "wordpress_url" {
  description = "URL to access WordPress"
  value       = "http://${var.raspberry_pi_ip}:${var.wordpress_port}"
}

output "wordpress_admin_url" {
  description = "URL to access WordPress admin"
  value       = "http://${var.raspberry_pi_ip}:${var.wordpress_port}/wp-admin"
}

output "wordpress_credentials" {
  description = "WordPress admin credentials"
  value = {
    username = var.wordpress_user
    password = random_password.wordpress_password.result
  }
  sensitive = true
}

output "mariadb_root_password" {
  description = "MariaDB root password"
  value       = random_password.mariadb_password.result
  sensitive   = true
}

output "phpmyadmin_url" {
  description = "URL to access phpMyAdmin"
  value       = var.deploy_phpmyadmin ? "http://${var.raspberry_pi_ip}:${var.phpmyadmin_port}" : "Not deployed"
}

output "redis_connection" {
  description = "Redis connection details"
  value = {
    host     = "${var.raspberry_pi_ip}"
    port     = var.redis_port
    password = random_password.redis_password.result
  }
  sensitive = true
}

output "nginx_url" {
  description = "URL to access Nginx"
  value       = "http://${var.raspberry_pi_ip}:${var.nginx_port}"
}

output "helm_releases" {
  description = "Helm releases deployed"
  value = [
    "wordpress (namespace: wordpress)",
    "redis (namespace: redis)",
    "nginx (namespace: helm-demo)",
    var.deploy_phpmyadmin ? "phpmyadmin (namespace: wordpress)" : null
  ]
}

output "verification_commands" {
  description = "Commands to verify Helm deployments"
  value = <<-EOT
    # List Helm releases:
    helm list -A

    # Check WordPress:
    helm status wordpress -n wordpress
    curl http://${var.raspberry_pi_ip}:${var.wordpress_port}

    # Check Redis:
    helm status redis -n redis
    kubectl exec -n redis -it svc/redis-master -- redis-cli -a <password> PING

    # Get WordPress password:
    kubectl get secret wordpress -n wordpress -o jsonpath="{.data.wordpress-password}" | base64 -d

    # Get Redis password:
    kubectl get secret redis -n redis -o jsonpath="{.data.redis-password}" | base64 -d
  EOT
}
