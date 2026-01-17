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

variable "wordpress_user" {
  description = "WordPress admin username"
  type        = string
  default     = "admin"
}

variable "wordpress_email" {
  description = "WordPress admin email"
  type        = string
  default     = "admin@example.com"
}

variable "wordpress_port" {
  description = "NodePort for WordPress"
  type        = number
  default     = 30880
}

variable "redis_port" {
  description = "NodePort for Redis"
  type        = number
  default     = 30637
}

variable "redis_replicas" {
  description = "Number of Redis replicas"
  type        = number
  default     = 1
}

variable "nginx_port" {
  description = "NodePort for Nginx"
  type        = number
  default     = 30888
}

variable "phpmyadmin_port" {
  description = "NodePort for phpMyAdmin"
  type        = number
  default     = 30881
}

variable "deploy_phpmyadmin" {
  description = "Deploy phpMyAdmin for database management"
  type        = bool
  default     = true
}
