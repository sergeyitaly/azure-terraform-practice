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

variable "registry_node_port" {
  description = "NodePort for the registry"
  type        = number
  default     = 30500
}

variable "registry_ui_node_port" {
  description = "NodePort for the registry UI"
  type        = number
  default     = 30580
}

variable "storage_size" {
  description = "Storage size for the registry"
  type        = string
  default     = "5Gi"
}

variable "deploy_ui" {
  description = "Deploy the registry web UI"
  type        = bool
  default     = true
}
