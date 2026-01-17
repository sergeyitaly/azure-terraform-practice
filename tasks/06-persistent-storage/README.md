# Task 06: Persistent Storage

## Objective
Learn Kubernetes persistent storage concepts by deploying applications with PersistentVolumes and PersistentVolumeClaims.

## What You'll Learn
- PersistentVolumes (PV) and PersistentVolumeClaims (PVC)
- Storage classes
- Volume access modes
- StatefulSets for stateful applications
- Data persistence across pod restarts

## Local Equivalent to Azure
| Azure Service | Local Equivalent |
|---------------|------------------|
| Azure Disk | HostPath PV |
| Azure Files | Local/NFS storage |
| Azure Blob Storage | MinIO |
| Storage Account | Local filesystem |

## Instructions

1. Deploy storage examples:
   ```bash
   terraform init
   terraform plan
   terraform apply
   ```

## Verification Steps

### From your laptop:
```bash
export KUBECONFIG=/home/pi/.kube/config

# Check PersistentVolumes
kubectl get pv

# Check PersistentVolumeClaims
kubectl get pvc -n storage-demo

# Check pods
kubectl get pods -n storage-demo

# Check storage classes
kubectl get sc
```

### Test data persistence:
```bash
# Write data to the persistent volume
kubectl exec -n storage-demo deploy/writer-app -- sh -c "echo 'Hello from Terraform! $(date)' >> /data/messages.txt"

# Read the data
kubectl exec -n storage-demo deploy/reader-app -- cat /shared-data/messages.txt

# Delete the writer pod
kubectl delete pod -n storage-demo -l app=writer

# Wait for pod to restart and verify data still exists
kubectl exec -n storage-demo deploy/writer-app -- cat /data/messages.txt
```

### Access MinIO (S3-compatible storage):
```bash
# Open MinIO console
open http://192.168.1.17:30900

# Credentials: minioadmin / minioadmin
```

### SSH to Raspberry Pi to verify:
```bash
ssh pi@192.168.1.17

# Check actual storage on host
ls -la /opt/k8s-storage/

# See data written by pods
cat /opt/k8s-storage/shared-data/messages.txt

# Check disk usage
du -sh /opt/k8s-storage/*

# Check PV status
sudo k3s kubectl describe pv

# Check storage in pods
sudo k3s kubectl exec -n storage-demo deploy/writer-app -- df -h /data
```

### Test MinIO from CLI:
```bash
# Install mc (MinIO client) if needed
# brew install minio/stable/mc

# Configure mc
mc alias set pi-minio http://192.168.1.17:30900 minioadmin minioadmin

# Create a bucket
mc mb pi-minio/test-bucket

# Upload a file
echo "test file" | mc pipe pi-minio/test-bucket/test.txt

# List files
mc ls pi-minio/test-bucket
```

## Expected Output
- PersistentVolumes created on Raspberry Pi
- Data persists across pod restarts
- MinIO S3-compatible storage running
- Shared storage between pods

## Cleanup
```bash
terraform destroy

# Clean up host storage (on Pi)
ssh pi@192.168.1.17 "sudo rm -rf /opt/k8s-storage/*"
```

## Challenge
- Create a dynamic provisioner
- Set up NFS storage
- Implement volume snapshots (concept)
- Create storage quotas
