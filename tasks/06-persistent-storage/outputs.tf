output "persistent_volumes" {
  description = "PersistentVolumes created"
  value = {
    shared   = kubernetes_persistent_volume.shared_pv.metadata[0].name
    database = kubernetes_persistent_volume.database_pv.metadata[0].name
    minio    = kubernetes_persistent_volume.minio_pv.metadata[0].name
  }
}

output "postgres_connection" {
  description = "PostgreSQL connection details"
  value = {
    host     = var.raspberry_pi_ip
    port     = var.postgres_node_port
    database = "demo"
    user     = "admin"
  }
}

output "postgres_url" {
  description = "PostgreSQL connection string"
  value       = "postgresql://admin:${var.postgres_password}@${var.raspberry_pi_ip}:${var.postgres_node_port}/demo"
  sensitive   = true
}

output "minio_console_url" {
  description = "MinIO console URL"
  value       = "http://${var.raspberry_pi_ip}:${var.minio_console_node_port}"
}

output "minio_api_url" {
  description = "MinIO API URL (S3 compatible)"
  value       = "http://${var.raspberry_pi_ip}:${var.minio_api_node_port}"
}

output "minio_credentials" {
  description = "MinIO credentials"
  value = {
    access_key = "minioadmin"
    secret_key = "minioadmin"
  }
  sensitive = true
}

output "verification_commands" {
  description = "Commands to verify storage"
  value       = <<-EOT
    # Check PersistentVolumes:
    kubectl get pv

    # Check PersistentVolumeClaims:
    kubectl get pvc -n storage-demo

    # Test shared storage:
    kubectl exec -n storage-demo deploy/writer-app -- cat /data/messages.txt

    # Connect to PostgreSQL:
    psql postgresql://admin:${var.postgres_password}@${var.raspberry_pi_ip}:${var.postgres_node_port}/demo
  EOT
  sensitive   = true
}
