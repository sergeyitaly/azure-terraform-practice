# Task 07: Ingress Controller

## Objective
Deploy an Ingress Controller to route external traffic to multiple services using hostnames and paths.

## What You'll Learn
- Ingress resources and controllers
- Path-based routing
- Host-based routing
- TLS termination basics
- Load balancing concepts

## Local Equivalent to Azure
| Azure Service | Local Equivalent |
|---------------|------------------|
| Azure Application Gateway | NGINX Ingress |
| Azure Front Door | Traefik Ingress |
| Azure Load Balancer | K3s ServiceLB |

## Instructions

1. Deploy the ingress setup:
   ```bash
   terraform init
   terraform plan
   terraform apply
   ```

2. Add hostnames to your `/etc/hosts` file (on laptop):
   ```bash
   echo "192.168.1.17 app1.local app2.local api.local" | sudo tee -a /etc/hosts
   ```

## Verification Steps

### From your laptop:
```bash
export KUBECONFIG=/home/pi/.kube/config

# Check Ingress Controller
kubectl get pods -n ingress-nginx

# Check Ingress resources
kubectl get ingress -n ingress-demo

# Check services
kubectl get svc -n ingress-demo
```

### Test path-based routing:
```bash
PI_IP="192.168.1.17"

# Root path - App 1
curl http://$PI_IP/

# /api path - API service
curl http://$PI_IP/api/

# /app2 path - App 2
curl http://$PI_IP/app2/
```

### Test host-based routing (requires /etc/hosts entry):
```bash
# Different apps based on hostname
curl http://app1.local/
curl http://app2.local/
curl http://api.local/
```

### SSH to Raspberry Pi to verify:
```bash
ssh pi@192.168.1.17

# Check Ingress Controller logs
sudo k3s kubectl logs -n ingress-nginx -l app.kubernetes.io/component=controller

# Check Ingress configuration
sudo k3s kubectl describe ingress -n ingress-demo

# Check endpoints
sudo k3s kubectl get endpoints -n ingress-demo

# Check NGINX config inside controller
sudo k3s kubectl exec -n ingress-nginx deploy/ingress-nginx-controller -- cat /etc/nginx/nginx.conf | grep -A5 "location"
```

## Expected Output
- Path `/` routes to App1
- Path `/api/` routes to API
- Path `/app2/` routes to App2
- Host `app1.local` routes to App1
- Host `api.local` routes to API

## Cleanup
```bash
terraform destroy

# Remove hosts entries
sudo sed -i '' '/app1.local/d' /etc/hosts
```

## Challenge
- Add TLS with self-signed certificates
- Implement rate limiting
- Add custom headers
- Configure sticky sessions
