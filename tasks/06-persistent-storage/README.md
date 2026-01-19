# Task 06: Persistent Storage

## Objective
Learn Kubernetes storage concepts with PostgreSQL and MinIO (S3-compatible storage).

## Learning Objectives
- PersistentVolumes (PV) and PersistentVolumeClaims (PVC)
- Storage classes
- Volume access modes (ReadWriteOnce, ReadWriteMany)
- StatefulSets for stateful applications
- Data persistence across pod restarts

## Azure Equivalent
| Azure Service | Local Equivalent |
|---------------|------------------|
| Azure Managed Disks | PersistentVolumes |
| Azure Files | PVC with ReadWriteMany |
| Azure Blob Storage | MinIO |
| Azure Database for PostgreSQL | PostgreSQL on K8s |

---

## Terraform Resources to Create

| Resource Type | Name | Purpose |
|---------------|------|---------|
| `kubernetes_namespace` | `storage-demo` | Isolated environment |
| `kubernetes_persistent_volume` | `shared-pv` | Shared storage |
| `kubernetes_persistent_volume` | `postgres-pv` | PostgreSQL storage |
| `kubernetes_persistent_volume` | `minio-pv` | MinIO storage |
| `kubernetes_persistent_volume_claim` | `postgres-pvc` | PostgreSQL claim |
| `kubernetes_persistent_volume_claim` | `minio-pvc` | MinIO claim |
| `kubernetes_secret` | `postgres-secret` | DB credentials |
| `kubernetes_deployment` | `postgres` | PostgreSQL database |
| `kubernetes_deployment` | `minio` | MinIO S3 storage |
| `kubernetes_service` | `postgres` (ClusterIP) | Internal DB access |
| `kubernetes_service` | `minio` (NodePort) | MinIO Console |

### Resource Diagram
```
┌──────────────────────────────────────────────────────────────┐
│ Namespace: storage-demo                                       │
│                                                               │
│  ┌─────────────────────┐      ┌─────────────────────┐       │
│  │ PV: postgres-pv     │      │ PV: minio-pv        │       │
│  │ /opt/.../postgres   │      │ /opt/.../minio      │       │
│  └──────────┬──────────┘      └──────────┬──────────┘       │
│             │                             │                   │
│  ┌──────────▼──────────┐      ┌──────────▼──────────┐       │
│  │ PVC: postgres-pvc   │      │ PVC: minio-pvc      │       │
│  └──────────┬──────────┘      └──────────┬──────────┘       │
│             │                             │                   │
│  ┌──────────▼──────────┐      ┌──────────▼──────────┐       │
│  │ Deployment          │      │ Deployment          │       │
│  │ postgres            │      │ minio               │       │
│  │ Port: 5432          │      │ Port: 9000, 9001    │       │
│  └──────────┬──────────┘      └──────────┬──────────┘       │
│             │                             │                   │
│  ┌──────────▼──────────┐      ┌──────────▼──────────┐       │
│  │ Service: postgres   │      │ Service: minio      │       │
│  │ ClusterIP           │      │ NodePort: 30900     │       │
│  └─────────────────────┘      └─────────────────────┘       │
└──────────────────────────────────────────────────────────────┘
              │                             │
              ▼                             ▼
      Internal only              http://<PI_IP>:30900
    (port-forward)                   (MinIO Console)
```

---

## Service Endpoints

| Service | Port | URL | Expected Result |
|---------|------|-----|-----------------|
| MinIO Console | 30900 | `http://<PI_IP>:30900` | MinIO login (minioadmin/minioadmin) |
| MinIO API | 30901 | `http://<PI_IP>:30901` | S3 API endpoint |
| PostgreSQL | 30543 | `<PI_IP>:30543` | TCP database |

---

## Instructions

1. Deploy storage resources:
   ```bash
   terraform init
   terraform plan
   terraform apply
   ```

---

## Verification Steps

### From your laptop:
```bash
export KUBECONFIG=~/.kube/pi-config

# Check PersistentVolumes
kubectl get pv

# Check PersistentVolumeClaims
kubectl get pvc -n storage-demo

# Check pods
kubectl get pods -n storage-demo
```

### Access MinIO:
```bash
# Open MinIO Console
open http://192.168.1.17:30900

# Login: minioadmin / minioadmin
```

### Access PostgreSQL:
```bash
# Connect with psql
psql -h 192.168.1.17 -p 30543 -U postgres
```

### Test Persistence:
```bash
# Create data
kubectl exec -n storage-demo deploy/postgres -- psql -U postgres -c "CREATE TABLE test (id serial, name text);"
kubectl exec -n storage-demo deploy/postgres -- psql -U postgres -c "INSERT INTO test (name) VALUES ('hello');"

# Delete pod
kubectl delete pod -n storage-demo -l app=postgres

# Wait for restart, then check data still exists
kubectl exec -n storage-demo deploy/postgres -- psql -U postgres -c "SELECT * FROM test;"
```

---

## Expected Output
- MinIO Console at `http://192.168.1.17:30900`
- Data persists when pods are deleted and recreated
- PVCs show as "Bound"

---

## Cleanup
```bash
terraform destroy
```

---

## Challenge
- Implement a StatefulSet instead of Deployment
- Configure MinIO with multiple drives
- Create storage classes with different reclaim policies
