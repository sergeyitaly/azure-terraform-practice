output "vault_url" {
  description = "URL to access Vault UI"
  value       = "http://${var.raspberry_pi_ip}:${var.vault_node_port}"
}

output "vault_token" {
  description = "Vault root token (for dev mode)"
  value       = random_password.vault_token.result
  sensitive   = true
}

output "vault_env_commands" {
  description = "Commands to set up Vault environment"
  value = <<-EOT
    export VAULT_ADDR="http://${var.raspberry_pi_ip}:${var.vault_node_port}"
    export VAULT_TOKEN="${random_password.vault_token.result}"
  EOT
  sensitive = true
}

output "demo_secrets" {
  description = "Demo secrets created"
  value = <<-EOT
    Demo secrets have been created at:
    - secret/data/demo/credentials (username, password)
    - secret/data/demo/api-config (api_key, environment)

    Read them with:
    curl -H "X-Vault-Token: $VAULT_TOKEN" $VAULT_ADDR/v1/secret/data/demo/credentials
  EOT
}

output "verification_commands" {
  description = "Commands to verify Vault"
  value = <<-EOT
    # Check Vault health:
    curl http://${var.raspberry_pi_ip}:${var.vault_node_port}/v1/sys/health

    # List secrets (set VAULT_TOKEN first):
    curl -H "X-Vault-Token: $VAULT_TOKEN" http://${var.raspberry_pi_ip}:${var.vault_node_port}/v1/secret/metadata?list=true
  EOT
}
