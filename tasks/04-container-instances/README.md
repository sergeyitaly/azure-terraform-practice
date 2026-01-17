# Task 04: Container Instances (like ACI)

## Objective
Deploy standalone Docker containers on Raspberry Pi using Terraform - similar to Azure Container Instances (ACI).

## What You'll Learn
- Docker provider for Terraform
- Managing containers without Kubernetes
- Container networking
- Environment variables and volumes

## Local Equivalent to Azure
| Azure Service | Local Equivalent |
|---------------|------------------|
| Azure Container Instances (ACI) | Docker containers |
| ACI container groups | Docker networks |
| ACI volumes | Docker volumes |

## Prerequisites
Ensure Docker is running on your Raspberry Pi and accessible via SSH.

## Instructions

1. Deploy containers:
   ```bash
   terraform init
   terraform plan
   terraform apply
   ```

## Verification Steps

### From your laptop:
```bash
# Check web app
curl http://192.168.1.17:8080

# Check API
curl http://192.168.1.17:8081/api

# Check Redis
nc -zv 192.168.1.17 6379
```

### SSH to Raspberry Pi to verify:
```bash
ssh pi@192.168.1.17

# List running containers
docker ps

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
docker volume ls
docker volume inspect terraform-data
```

### Test container communication:
```bash
ssh pi@192.168.1.17

# Test if API can reach Redis
docker exec terraform-api ping -c 2 redis

# Check network connectivity
docker exec terraform-webapp curl -s http://api:3000/health
```

## Expected Output
- Web app at `http://192.168.1.17:8080`
- API at `http://192.168.1.17:8081`
- Redis available internally on the network
- All containers in the same Docker network

## Cleanup
```bash
terraform destroy
```

## Challenge
- Add health checks to all containers
- Create a docker-compose equivalent setup
- Add container restart policies
- Mount a config file from the host
