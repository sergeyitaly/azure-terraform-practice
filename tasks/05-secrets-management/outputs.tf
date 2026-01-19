output "vault_ui_url" {
  value = "http://192.168.1.17:30820/ui"
}

output "vault_api_url" {
  value = "http://192.168.1.17:30820"
}

output "vault_root_token" {
  value     = random_password.vault_token.result
  sensitive = true
}

output "verification_commands" {
  value = <<-EOT
  Verification Steps:
  1. Check pod: kubectl get pods -n vault
  2. Check service: kubectl get svc -n vault
  3. Check PV: kubectl get pv
  4. Check PVC: kubectl get pvc -n vault
  5. Test Vault: curl http://192.168.1.17:30820/v1/sys/health
  6. Login with token from: terraform output -raw vault_root_token
  EOT
}