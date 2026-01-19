variable "kubeconfig_path" {
  description = "Path to kubeconfig file"
  type        = string
  default     = "~/.kube/pi-config"
}

variable "vault_node_port" {
  description = "NodePort for Vault service"
  type        = number
  default     = 30820
}