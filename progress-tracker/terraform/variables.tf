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

variable "tracker_port" {
  description = "NodePort for the progress tracker"
  type        = number
  default     = 30999
}

variable "tracker_image" {
  description = "Docker image for the progress tracker"
  type        = string
  default     = "docker.io/library/terraform-progress:latest"
}
