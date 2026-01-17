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

variable "ingress_http_port" {
  description = "NodePort for Ingress HTTP"
  type        = number
  default     = 30080
}

variable "ingress_https_port" {
  description = "NodePort for Ingress HTTPS"
  type        = number
  default     = 30443
}
