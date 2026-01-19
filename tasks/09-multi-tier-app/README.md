# Task 09: Multi-tier Application

## Objective
Deploy a complete multi-tier application with frontend, backend API, database, and cache.

## Learning Objectives
- Multi-tier application architecture
- Service-to-service communication
- Database connectivity
- Health checks and readiness probes
- Application dependencies

## Azure Equivalent
| Azure Service | Local Equivalent |
|---------------|------------------|
| Azure App Service (Frontend) | Nginx Frontend |
| Azure Functions (API) | Node.js Backend |
| Azure Database for PostgreSQL | PostgreSQL |
| Azure Cache for Redis | Redis |

---
## Delete existed 
export KUBECONFIG=~/.kube/pi-config
terraform init && terraform destroy -auto-approve && terraform init && terraform plan && terraform apply -auto-approve

# Delete everything in the namespace
kubectl delete all --all -n multi-tier
kubectl delete pvc --all -n multi-tier
kubectl delete configmap --all -n multi-tier
kubectl delete secret --all -n multi-tier
kubectl delete namespace multi-tier
kubectl delete pv postgres-pv-multi

## Terraform Resources to Create

| Resource Type | Name | Purpose |
|---------------|------|---------|
| `kubernetes_namespace` | `multi-tier` | Isolated environment |
| `kubernetes_persistent_volume` | `postgres-pv-multi` | DB storage |
| `kubernetes_persistent_volume_claim` | `postgres-pvc` | DB storage claim |
| `kubernetes_secret` | `db-credentials` | Database credentials |
| `kubernetes_config_map` | `backend-config` | API configuration |
| `kubernetes_config_map` | `frontend-config` | Frontend HTML |
| `kubernetes_deployment` | `postgres` | PostgreSQL database |
| `kubernetes_deployment` | `redis` | Redis cache |
| `kubernetes_deployment` | `backend` | Node.js API |
| `kubernetes_deployment` | `frontend` | Nginx frontend |
| `kubernetes_service` | `postgres` (ClusterIP) | Internal DB |
| `kubernetes_service` | `redis` (ClusterIP) | Internal cache |
| `kubernetes_service` | `backend` (NodePort) | API endpoint |
| `kubernetes_service` | `frontend` (NodePort) | Web UI |

### Architecture Diagram
```
                    External Traffic
                          │
          ┌───────────────┴───────────────┐
          ▼                               ▼
┌─────────────────┐             ┌─────────────────┐
│ Frontend        │             │ Backend API     │
│ :30800          │────────────▶│ :30801          │
│ (Nginx)         │             │ (Node.js)       │
└─────────────────┘             └────────┬────────┘
                                         │
                    ┌────────────────────┼────────────────────┐
                    ▼                                         ▼
          ┌─────────────────┐                     ┌─────────────────┐
          │ PostgreSQL      │                     │ Redis           │
          │ (ClusterIP)     │                     │ (ClusterIP)     │
          │ Database        │                     │ Cache           │
          └─────────────────┘                     └─────────────────┘
```

---

## Service Endpoints

| Service | Port | URL | Expected Result |
|---------|------|-----|-----------------|
| Frontend | 30800 | `http://<PI_IP>:30800` | Web UI |
| Backend Health | 30801 | `http://<PI_IP>:30801/health` | `{"status":"healthy"}` |
| API Status | 30801 | `http://<PI_IP>:30801/api/status` | Service info |
| API Users | 30801 | `http://<PI_IP>:30801/api/users` | Users from DB |

---

## Instructions

1. Deploy the application:
   ```bash
   terraform init
   terraform plan
   terraform apply
   ```

**Note**: Backend may take 2-3 minutes to start (npm install).

---

## Verification Steps

### From your laptop:
```bash
export KUBECONFIG=~/.kube/pi-config

# Check all pods
kubectl get pods -n multi-tier

# Wait for all pods to be Running
kubectl get pods -n multi-tier -w
```

### Test the stack:
```bash
PI_IP="192.168.1.17"

# Frontend (Web UI)
curl http://$PI_IP:30800
open http://$PI_IP:30800

# Backend health check
curl http://$PI_IP:30801/health

# API status
curl http://$PI_IP:30801/api/status

# Get users from database
curl http://$PI_IP:30801/api/users

# Check Redis cache
curl http://$PI_IP:30801/api/cache/stats
```

### Test internal connectivity:
```bash
# Check database connection
kubectl exec -n multi-tier deploy/postgres -- pg_isready -U appuser
# Expected: accepting connections

# Check Redis
kubectl exec -n multi-tier deploy/redis -- redis-cli ping
# Expected: PONG

# Test backend → database
kubectl exec -n multi-tier deploy/backend -- wget -qO- http://localhost:3000/api/users
```

### SSH to Raspberry Pi to verify:
```bash
ssh pi@192.168.1.17

# Check all pods
sudo k3s kubectl get pods -n multi-tier

# Check PostgreSQL data
sudo k3s kubectl exec -n multi-tier deploy/postgres -- psql -U appuser -d appdb -c "SELECT * FROM users;"

# Check backend logs
sudo k3s kubectl logs -n multi-tier -l app=backend --tail=50
```

---

## Expected Output
- Frontend at `http://192.168.1.17:30800` shows web UI
- Backend API returns JSON responses
- Database contains seeded users
- Redis cache is connected

---

## Data Flow

1. **User** → Frontend (`:30800`) - Static HTML/JS
2. **Frontend JS** → Backend API (`:30801`) - REST calls
3. **Backend** → PostgreSQL - User data queries
4. **Backend** → Redis - Caching layer

---

## Cleanup
```bash
terraform destroy
```

---

## Challenge
- Add horizontal pod autoscaling
- Implement database migrations
- Add API rate limiting
- Set up a message queue (RabbitMQ)
