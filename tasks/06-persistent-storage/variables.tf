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

variable "postgres_password" {
  description = "PostgreSQL password"
  type        = string
  default     = "postgres123"
  sensitive   = true
}

variable "postgres_node_port" {
  description = "NodePort for PostgreSQL"
  type        = number
  default     = 30543
}

variable "minio_console_node_port" {
  description = "NodePort for MinIO console"
  type        = number
  default     = 30900
}

variable "minio_api_node_port" {
  description = "NodePort for MinIO API"
  type        = number
  default     = 30901
}
