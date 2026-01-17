variable "raspberry_pi_ip" {
  description = "IP address of the Raspberry Pi"
  type        = string
  default     = "192.168.1.17"
}

variable "webapp_port" {
  description = "External port for the web application"
  type        = number
  default     = 8080
}

variable "api_port" {
  description = "External port for the API"
  type        = number
  default     = 8081
}

variable "expose_redis" {
  description = "Whether to expose Redis port externally"
  type        = bool
  default     = false
}
