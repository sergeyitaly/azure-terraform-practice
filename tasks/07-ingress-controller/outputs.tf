output "ingress_url" {
  description = "Base URL for the Ingress controller"
  value       = "http://${var.raspberry_pi_ip}:${var.ingress_http_port}"
}

output "path_routing" {
  description = "Path-based routing URLs"
  value = {
    app1 = "http://${var.raspberry_pi_ip}:${var.ingress_http_port}/"
    app2 = "http://${var.raspberry_pi_ip}:${var.ingress_http_port}/app2/"
    api  = "http://${var.raspberry_pi_ip}:${var.ingress_http_port}/api/"
  }
}

output "host_routing" {
  description = "Host-based routing (requires /etc/hosts entry)"
  value = {
    app1 = "http://app1.local:${var.ingress_http_port}/"
    app2 = "http://app2.local:${var.ingress_http_port}/"
    api  = "http://api.local:${var.ingress_http_port}/"
  }
}

output "hosts_entry" {
  description = "Add this to /etc/hosts"
  value       = "${var.raspberry_pi_ip} app1.local app2.local api.local"
}

output "verification_commands" {
  description = "Commands to verify ingress"
  value       = <<-EOT
    # Test path-based routing:
    curl http://${var.raspberry_pi_ip}:${var.ingress_http_port}/
    curl http://${var.raspberry_pi_ip}:${var.ingress_http_port}/api/
    curl http://${var.raspberry_pi_ip}:${var.ingress_http_port}/app2/

    # Add to /etc/hosts first, then test host-based:
    curl http://app1.local:${var.ingress_http_port}/
  EOT
}
