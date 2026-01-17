variable "kubeconfig_path" {
  description = "Path to kubeconfig file"
  type        = string
  default     = "/home/pi/.kube/config"
}

variable "raspberry_pi_ip" {
  description = "IP address of the Raspberry Pi"
  type        = string
  default     = "192.168.1.17"
}

variable "prometheus_node_port" {
  description = "NodePort for Prometheus"
  type        = number
  default     = 30090
}

variable "grafana_node_port" {
  description = "NodePort for Grafana"
  type        = number
  default     = 30030
}

variable "grafana_admin_password" {
  description = "Grafana admin password"
  type        = string
  default     = "admin"
  sensitive   = true
}
