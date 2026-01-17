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

variable "app_name" {
  description = "Application name"
  type        = string
  default     = "TerraformConfigDemo"
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "development"
}

variable "log_level" {
  description = "Log level"
  type        = string
  default     = "INFO"
}

variable "db_username" {
  description = "Database username"
  type        = string
  default     = "appuser"
}

variable "nginx_node_port" {
  description = "NodePort for nginx demo"
  type        = number
  default     = 30880
}
