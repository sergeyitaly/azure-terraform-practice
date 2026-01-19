# Task 04: Container Instances (like ACI)

## Objective
Deploy standalone Docker containers on Raspberry Pi using Terraform - similar to Azure Container Instances (ACI).

## Learning Objectives
- Docker provider for Terraform
- Managing containers without Kubernetes
- Container networking
- Environment variables and volumes
- Container health checks

## Azure Equivalent
| Azure Service | Local Equivalent |
|---------------|------------------|
| Azure Container Instances (ACI) | Docker containers |
| ACI container groups | Docker networks |
| ACI volumes | Docker volumes |

---

## Terraform Resources to Create

| Resource Type | Name | Purpose |
|---------------|------|---------|
| `docker_network` | `terraform-network` | Bridge network for containers |
| `docker_volume` | `terraform-data` | Persistent data storage |
| `docker_container` | `terraform-webapp` | Nginx web application |
| `docker_container` | `terraform-api` | Backend API service |
| `docker_container` | `terraform-redis` | Redis cache |

### Resource Diagram
```
┌──────────────────────────────────────────────────────────────┐
│ Docker Network: terraform-network                             │
│                                                               │
│  ┌─────────────────┐  ┌─────────────────┐  ┌──────────────┐ │
│  │ Container       │  │ Container       │  │ Container    │ │
│  │ terraform-webapp│  │ terraform-api   │  │ terraform-   │ │
│  │                 │  │                 │  │ redis        │ │
│  │ nginx           │  │ node:alpine     │  │ redis:alpine │ │
│  │ Port: 8082      │  │ Port: 8081      │  │ Port: 6379   │ │
│  └────────┬────────┘  └────────┬────────┘  └──────┬───────┘ │
│           │                    │                   │         │
│           └────────────────────┼───────────────────┘         │
│                                │                              │
│                    ┌───────────▼───────────┐                 │
│                    │ Volume: terraform-data │                 │
│                    └───────────────────────┘                 │
└──────────────────────────────────────────────────────────────┘
            │                    │
            ▼                    ▼
   http://<PI_IP>:8082   http://<PI_IP>:8081/api
```

---

## Service Endpoints

| Service | Port | URL | Expected Result |
|---------|------|-----|-----------------|
| Web App | 8082 | `http://<PI_IP>:8082` | Nginx welcome page |
| API | 8081 | `http://<PI_IP>:8081/api` | API JSON response |
| Redis | 6379 | `<PI_IP>:6379` | TCP (internal cache) |

---

## Prerequisites
Ensure Docker is running on your Raspberry Pi and accessible via SSH.

Configure SSH for Terraform Docker provider:
```bash
# Create or update ~/.ssh/config on your Mac:
cat >> ~/.ssh/config << 'EOF'
Host pi-docker
    HostName 192.168.1.17
    User pi
    IdentityFile ~/.ssh/pi_key
    StrictHostKeyChecking no
    UserKnownHostsFile /dev/null
EOF
```

---

## Instructions

1. Deploy containers:
   ```bash
   terraform init
   terraform plan
   terraform apply
   ```

---

## Verification Steps

### From your laptop:
```bash
# Check web app
curl http://192.168.1.17:8082

# Check API
curl http://192.168.1.17:8081/api

# Check Redis
nc -zv 192.168.1.17 6379
```

### SSH to Raspberry Pi to verify:
```bash
ssh pi@192.168.1.17

# List running containers
docker ps | grep terraform

# Check container logs
docker logs terraform-webapp
docker logs terraform-api
docker logs terraform-redis

# Check container resource usage
docker stats --no-stream

# Inspect container network
docker network inspect terraform-network

# Check container health
docker inspect terraform-webapp | jq '.[0].State.Health'

# Execute commands in container
docker exec terraform-webapp cat /etc/nginx/nginx.conf

# Check volumes
docker volume ls | grep terraform
docker volume inspect terraform-data
```

### Test container communication:
```bash
ssh pi@192.168.1.17

# Test if API can reach Redis
docker exec terraform-api ping -c 2 terraform-redis

# Check network connectivity
docker exec terraform-webapp curl -s http://terraform-api:3000/health
```

---

## Expected Output
- Web app at `http://192.168.1.17:8082`
- API at `http://192.168.1.17:8081`
- Redis available internally on the network
- All containers in the same Docker network

---

## Cleanup
```bash
terraform destroy
```

---

## Challenge
- Add health checks to all containers
- Create a docker-compose equivalent setup
- Add container restart policies
- Mount a config file from the host
- Add container resource limits
