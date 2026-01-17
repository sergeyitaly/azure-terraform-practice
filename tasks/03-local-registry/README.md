# Task 03: Local Docker Registry (like ACR)

## Objective
Deploy a private Docker registry on your Raspberry Pi - similar to Azure Container Registry (ACR).

## What You'll Learn
- Running a container registry
- Pushing and pulling images
- Registry authentication
- Kubernetes image pull secrets

## Local Equivalent to Azure
| Azure Service | Local Equivalent |
|---------------|------------------|
| Azure Container Registry (ACR) | Docker Registry v2 |
| ACR authentication | Basic auth / htpasswd |
| ACR webhooks | Registry notifications |

## Instructions

1. Deploy the registry:
   ```bash
   terraform init
   terraform plan
   terraform apply
   ```

2. Configure Docker to trust the registry (on your laptop):
   ```bash
   # Add to /etc/docker/daemon.json (Linux) or Docker Desktop settings
   {
     "insecure-registries": ["192.168.1.17:30500"]
   }
   # Restart Docker after this change
   ```

## Verification Steps

### From your laptop:
```bash
export KUBECONFIG=/home/pi/.kube/config

# Check registry pod
kubectl get pods -n registry

# Check registry service
kubectl get svc -n registry
```

### Test the registry:
```bash
PI_IP="192.168.1.17"

# Check registry is running
curl http://$PI_IP:30500/v2/_catalog

# Pull a small image, tag it, and push
docker pull alpine:latest
docker tag alpine:latest $PI_IP:30500/my-alpine:v1
docker push $PI_IP:30500/my-alpine:v1

# Verify it's in the registry
curl http://$PI_IP:30500/v2/_catalog
curl http://$PI_IP:30500/v2/my-alpine/tags/list
```

### SSH to Raspberry Pi to verify:
```bash
ssh pi@192.168.1.17

# Check registry storage
sudo k3s kubectl exec -n registry deploy/registry -- ls /var/lib/registry/docker/registry/v2/repositories

# Check registry logs
sudo k3s kubectl logs -n registry -l app=registry

# Check disk usage of registry
sudo k3s kubectl exec -n registry deploy/registry -- du -sh /var/lib/registry
```

### Deploy an app using your registry:
```bash
# Create a deployment using your pushed image
kubectl run test-app --image=192.168.1.17:30500/my-alpine:v1 -- sleep 3600
kubectl get pods
```

## Expected Output
- Registry UI/API at `http://192.168.1.17:30500/v2/_catalog`
- Ability to push/pull images
- Images stored on Raspberry Pi

## Cleanup
```bash
terraform destroy

# Remove test images from local Docker
docker rmi 192.168.1.17:30500/my-alpine:v1
```

## Challenge
- Add basic authentication to the registry
- Deploy Registry UI for web interface
- Set up garbage collection for unused images
- Create a Kubernetes ImagePullSecret for the registry
