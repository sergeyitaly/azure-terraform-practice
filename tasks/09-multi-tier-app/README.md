# Task 09: Multi-tier Application

## Objective
Deploy a complete multi-tier application with frontend, backend API, and database - simulating a real-world architecture.

## What You'll Learn
- Multi-tier application architecture
- Service-to-service communication
- Database connectivity
- Health checks and readiness probes
- Application dependencies

## Architecture

```
┌─────────────┐     ┌─────────────┐     ┌─────────────┐
│   Frontend  │────▶│   Backend   │────▶│   Database  │
│   (React)   │     │   (API)     │     │  (Postgres) │
│   Port 80   │     │   Port 3000 │     │   Port 5432 │
└─────────────┘     └─────────────┘     └─────────────┘
       │                   │                    │
       └───────────────────┴────────────────────┘
                           │
                     ┌─────┴─────┐
                     │   Redis   │
                     │  (Cache)  │
                     │ Port 6379 │
                     └───────────┘
```

## Local Equivalent to Azure
| Azure Service | Local Equivalent |
|---------------|------------------|
| Azure App Service | K8s Deployment (Frontend) |
| Azure Functions | K8s Deployment (API) |
| Azure Database for PostgreSQL | PostgreSQL in K8s |
| Azure Cache for Redis | Redis in K8s |

## Instructions

1. Deploy the multi-tier application:
   ```bash
   terraform init
   terraform plan
   terraform apply
   ```

## Verification Steps

### From your laptop:
```bash
export KUBECONFIG=/home/pi/.kube/config

# Check all pods
kubectl get pods -n multi-tier

# Check all services
kubectl get svc -n multi-tier

# Watch pods come up
kubectl get pods -n multi-tier -w
```

### Access the application:
```bash
PI_IP="192.168.1.17"

# Frontend
curl http://$PI_IP:30800/

# Backend API health
curl http://$PI_IP:30801/health

# Backend API endpoints
curl http://$PI_IP:30801/api/status
curl http://$PI_IP:30801/api/users
```

### SSH to Raspberry Pi to verify:
```bash
ssh pi@192.168.1.17

# Check all pods are running
sudo k3s kubectl get pods -n multi-tier

# Check database is accepting connections
sudo k3s kubectl exec -n multi-tier deploy/postgres -- pg_isready

# Check Redis is working
sudo k3s kubectl exec -n multi-tier deploy/redis -- redis-cli ping

# Check backend can reach database
sudo k3s kubectl exec -n multi-tier deploy/backend -- nc -zv postgres 5432

# Check backend can reach Redis
sudo k3s kubectl exec -n multi-tier deploy/backend -- nc -zv redis 6379

# View backend logs
sudo k3s kubectl logs -n multi-tier deploy/backend

# Check database data
sudo k3s kubectl exec -n multi-tier deploy/postgres -- psql -U appuser -d appdb -c "SELECT * FROM users;"

# Monitor all pods
sudo k3s kubectl top pods -n multi-tier
```

### Test data flow:
```bash
# Create a user via API
curl -X POST http://$PI_IP:30801/api/users \
  -H "Content-Type: application/json" \
  -d '{"name":"John","email":"john@example.com"}'

# Get all users
curl http://$PI_IP:30801/api/users

# Check cache stats
curl http://$PI_IP:30801/api/cache/stats
```

## Expected Output
- Frontend accessible on port 30800
- API accessible on port 30801
- Database storing persistent data
- Redis caching working
- Services communicating internally

## Cleanup
```bash
terraform destroy
```

## Challenge
- Add a load balancer in front of frontend
- Implement database migrations
- Add API rate limiting with Redis
- Create horizontal pod autoscaling
