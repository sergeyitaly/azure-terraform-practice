variable "kubeconfig_path" {
  description = "Path to kubeconfig file"
  type        = string
  default     = "/home/pi/.kube/config"
}

variable "raspberry_pi_ip" {
  description = "IP address of the Raspberry Pi"
  type        = string
  default     = "192.168.1.17" # Change this to your Pi's IP
}

variable "replicas" {
  description = "Number of nginx replicas"
  type        = number
  default     = 2
}

variable "node_port" {
  description = "NodePort to expose the service"
  type        = number
  default     = 30001
}
