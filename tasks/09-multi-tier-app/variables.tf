variable "kubeconfig_path" {
  description = "Path to kubeconfig file"
  type        = string
  default     = "~/.kube/pi-config"
}

variable "raspberry_pi_ip" {
  description = "IP address of the Raspberry Pi"
  type        = string
  default     = "192.168.1.17"
}

variable "db_user" {
  description = "Database username"
  type        = string
  default     = "appuser"
}

variable "db_name" {
  description = "Database name"
  type        = string
  default     = "appdb"
}

variable "frontend_replicas" {
  description = "Number of frontend replicas"
  type        = number
  default     = 2
}

variable "backend_replicas" {
  description = "Number of backend replicas"
  type        = number
  default     = 1 # Reduced from 2 - npm install is slow on Pi
}

variable "frontend_port" {
  description = "NodePort for frontend"
  type        = number
  default     = 30800
}

variable "backend_port" {
  description = "NodePort for backend API"
  type        = number
  default     = 30801
}