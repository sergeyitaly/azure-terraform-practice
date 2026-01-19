output "registry_url" {
  description = "URL to access the registry API"
  value       = "http://${var.raspberry_pi_ip}:${var.registry_node_port}"
}

output "registry_ui_url" {
  description = "URL to access the registry UI"
  value       = var.deploy_ui ? "http://${var.raspberry_pi_ip}:${var.registry_ui_node_port}" : "UI not deployed"
}

output "docker_tag_example" {
  description = "Example command to tag and push an image"
  value       = <<-EOT
    # Tag an image for this registry:
    docker tag myimage:latest ${var.raspberry_pi_ip}:${var.registry_node_port}/myimage:v1

    # Push to registry:
    docker push ${var.raspberry_pi_ip}:${var.registry_node_port}/myimage:v1

    # Pull from registry:
    docker pull ${var.raspberry_pi_ip}:${var.registry_node_port}/myimage:v1
  EOT
}

output "catalog_url" {
  description = "URL to list all repositories"
  value       = "http://${var.raspberry_pi_ip}:${var.registry_node_port}/v2/_catalog"
}

output "insecure_registry_config" {
  description = "Docker daemon config needed for insecure registry"
  value       = <<-EOT
    Add to /etc/docker/daemon.json or Docker Desktop settings:
    {
      "insecure-registries": ["${var.raspberry_pi_ip}:${var.registry_node_port}"]
    }
  EOT
}
